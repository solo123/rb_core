#frozen_string_literal: true

module Ns
  class Url_Cms_AuthUsers < AppBase

    before do
      login_required!
    end

    # 将merchant_config中的allow_users迁移过来
    get '/migrate_init' do
      pooul_user_only!
      pm = PlatformMerchant.find(params[:merchant_id])
      pm.descendants.each do |m|
        AuthUser.where(merchant_id: m.id).destroy_all
        m.merchant_config.try(:allow_users).to_a.each do |au|
          AuthUser.create!(au.to_h.merge({ merchant_id: m.id, status: (au[:user_ids].to_a.length > 0) }))
        end
      end
      halt_ok
    end

    # merchant_id
    # real_name
    # idcard_num
    # mobile
    # images
    # 创建付款人
    post '/?' do
      doc = @t
      m = Merchant.find(@t[:merchant_id])
      pm = m.tenant_merchant? ? m.platform_merchant : m
      if pm.merchant_config[:au_need_audit]
        doc[:audit_status] = 1
        doc[:commit_user_id] = curr_uid
        doc[:commit_mid] = curr_mid
        # 20211129 add 发送通知
        t = Time.current.strftime('%F %T')
        job_doc = { merchant_id: m.id, audit_status: 1, audit_at: t, short_name: curr_merchant.dig(:business, :short_name) }
        Job::AuAudit.make_job!(job_doc + { receivers: 'self', commit_uid: doc[:commit_user_id], commit_mid: curr_mid })
        Job::AuAudit.make_job!(job_doc + { receivers: 'plat' })
      end
      au = AuthUser.create! doc
      halt_ok data: au
    end

    # 删除
    delete '/:id' do |id|
      AuthUser.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      @t.delete(:merchant_id) # 不允许修改商户id
      doc = @t
      au = AuthUser.find(id)
      m = Merchant.find(au[:merchant_id])
      pm = m.tenant_merchant? ? m.platform_merchant : m
      if pm.merchant_config[:au_need_audit]
        doc[:audit_status] = 1
        doc[:commit_user_id] = curr_uid
        doc[:commit_mid] = curr_mid
        # 20211129 add 发送通知
        t = Time.current.strftime('%F %T')
        job_doc = { merchant_id: m.id, audit_status: 1, audit_at: t, short_name: curr_merchant.dig(:business, :short_name) }
        Job::AuAudit.make_job!(job_doc + { receivers: 'self', commit_uid: doc[:commit_user_id], commit_mid: curr_mid })
        Job::AuAudit.make_job!(job_doc + { receivers: 'plat' })
      end
      au.update! doc
      halt_ok
    end

    # 审核
    post '/audit/:id' do |id|
      halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant[:business_type] == true
      pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      au = AuthUser.where(platform_merchant_id: pm_id).find(id)
      halt_err :auth_user_audit_status_err if au.audit_status.to_i != 1
      doc = au.slice(:merchant_id, :merchant_short_name, :commit_user_id, :commit_mid, :real_name, :idcard_num, :mobile, :images) + {
        auth_user_id: au.id,
        audit_status: @t[:audit_status],
        audit_desc: @t[:audit_desc],
        op_user_id: curr_uid,
      }
      AuditLog::AuthUser.create!(doc)
      au.update(audit_status: @t[:audit_status], audit_desc: @t[:audit_desc])
      # 20211129 add 发送通知
      t = Time.current.strftime('%F %T')
      job_doc = { merchant_id: au.merchant_id, audit_status: @t[:audit_status], audit_at: t, short_name: curr_merchant.dig(:business, :short_name) }
      Job::AuAudit.make_job!(job_doc + { receivers: 'self', commit_uid: doc[:commit_user_id], commit_mid: doc[:commit_mid] })
      halt_ok
    end

    # 批量审核
    post '/batch_audit' do
      halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant[:business_type] == true
      @t[:ids].each do |id|
        pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
        au = AuthUser.where(platform_merchant_id: pm_id).find(id)
        if au.audit_status.to_i == 1
          doc = au.slice(:merchant_id, :merchant_short_name, :commit_user_id, :commit_mid, :real_name, :idcard_num, :mobile, :images) + {
            auth_user_id: au.id,
            audit_status: @t[:audit_status],
            audit_desc: @t[:audit_desc],
            op_user_id: curr_uid,
          }
          AuditLog::AuthUser.create!(doc)
          au.update(audit_status: @t[:audit_status], audit_desc: @t[:audit_desc])
          # 20211129 add 发送通知
          t = Time.current.strftime('%F %T')
          job_doc = { merchant_id: au.merchant_id, audit_status: @t[:audit_status], audit_at: t, short_name: curr_merchant.dig(:business, :short_name) }
          Job::AuAudit.make_job(job_doc + { receivers: 'self', commit_uid: doc[:commit_user_id], commit_mid: doc[:commit_mid] })
        end
      end
      halt_ok
    end

    # 审核列表
    post '/audit_logs/search' do
      halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant[:business_type] == true
      d = AuditLog::AuthUser.where(:merchant_id.in => curr_merchant.descendant_ids)
      if @t[:merchant_id].present?
        d = d.where(merchant_id: @t[:merchant_id])
      end
      if @t[:op_user_id].present?
        d = d.where(op_user_id: @t[:op_user_id])
      end
      if @t[:audit_status].to_s != 'all'
        d = d.where(audit_status: @t[:audit_status])
      end
      # 操作时间
      d = d.where(created_at: { '$gt' => @t[:created_at_start] }) if @t[:created_at_start].present?
      d = d.where(created_at: { '$lt' => @t[:created_at_end] }) if @t[:created_at_end].present?
      data = page(d)
      commit_users = User.in(_id: data.pluck(:commit_user_id).uniq).pluck(:_id, :mobile).to_h
      halt_ok data: data.map{ |audit|
        audit.merge({
          commit_user_info: { mobile: commit_users[audit[:commit_user_id]] }
        })
      }
    end

    # 查询信息
    get '/:id' do |id|
      halt_ok data: AuthUser.find(id)
    end

    # 查询某个商户所有的
    get '/?' do
      aus = AuthUser.where(merchant_id: params[:merchant_id] || curr_mid)
      all_user_ids = aus.pluck(:user_ids).flatten.uniq
      sns_accounts = SnsAccount.in(user_id: all_user_ids).all
      halt_ok data: aus.map { |au|
        user_infos = au.user_ids&.map { |uid|
          wx_account = sns_accounts.select{ |sa| sa.user_id == uid && sa._type == 'Ns::SnsAccount::Wechat' }.first
          ali_account = sns_accounts.select{ |sa| sa.user_id == uid && sa._type == 'Ns::SnsAccount::Alipay' }.first
          {
            _id: uid,
            wx_info: {
              openid: wx_account.dig(:openid),
              wx_web_openid: wx_account.dig(:wx_web_openid),
              wx_mp_openid: wx_account.dig(:wx_mp_openid),
              wx_minipg_openid: wx_account.dig(:wx_minipg_openid),
              sex: wx_account.dig(:w_cache, :sex),
              nick_name: wx_account.dig(:w_cache, :nick_name),
              avatar_url: wx_account.dig(:w_cache, :avatar_url),
            }.compact_blank,
            ali_info: {
              openid: ali_account.dig(:openid),
              alipay_user_id: ali_account.dig(:alipay_user_id),
              sex: ali_account.dig(:w_cache, :sex),
              nick_name: ali_account.dig(:w_cache, :nick_name),
              avatar_url: ali_account.dig(:w_cache, :avatar_url),
            }.compact_blank,
          }.compact_blank
        }
        au.merge(user_infos: user_infos)
      }
    end

    # 列表查询
    post '/search' do
      real_name = @t.delete(:real_name) if @t && @t[:real_name]
      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]

      if curr_user.pooul?
        qable = AuthUser.where(@t || {})
      else
        # qable = AuthUser.where(platform_merchant_id: @t.delete(:platform_merchant_id)).where(@t || {})
        qable = AuthUser.where(:merchant_id.in => curr_merchant.descendant_ids).where(@t || {})
      end

      qable = qable.where(real_name: /#{ real_name }/) if real_name
      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at

      halt_ok data: page(qable)
    end

    EXPORT_AUTH_USERS = {
      platform_merchant_id:         '平台商户id',
      platform_merchant_short_name: '平台商户简称',
      merchant_id:                  '入驻商户id',
      merchant_short_name:          '入驻商户简称',
      real_name:                    '姓名',
      idcard_num:                   '身份证号码',
      mobile:                       '手机号码',
      carry_restricted_payer:       '是否法人/负责人',
      status:                       '认证状态',
      user_ids:                     '认证对应的用户ID',
      created_at:                   '创建时间',
      updated_at:                   '更新时间',
    }

    # 列表导出
    post '/export' do
      real_name = @t.delete(:real_name) if @t && @t[:real_name]

      export_auth_users = EXPORT_AUTH_USERS.clone
      if curr_user.pooul?
        qable = AuthUser.where(@t || {})
      else
        # qable = AuthUser.where(platform_merchant_id: @t.delete(:platform_merchant_id)).where(@t || {})
        qable = AuthUser.where(:merchant_id.in => curr_merchant.descendant_ids).where(@t || {})
        export_auth_users.delete(:platform_merchant_id)
        export_auth_users.delete(:platform_merchant_short_name)
        export_auth_users.delete(:user_ids)
      end

      qable = qable.where(real_name: /#{ real_name }/) if real_name

      fn = "exports/auth_users_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "付款人备案信息") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = export_auth_users.values
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          export_auth_users.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          qable.each do |d|
            data = export_auth_users.keys.map do |k|
              if k.in?([:created_at, :updated_at])
                v = d.try('[]', k.to_s).strftime('%F %T')
              else
                v = v.to_a.join(',') if k == :user_ids && v.present? # 必须放前面，否则数组会转成字符串
                v = _cent_to_yuan(k, d.try('[]', k.to_s))
                v = v.true? ? '已认证' : '未认证' if k == :status
                v = v.true? ? '是' : '否' if k == :carry_restricted_payer
              end
              v
            end
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

  end
end
