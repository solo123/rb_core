#frozen_string_literal: true

module Ns
  class ExportJob
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:ExportJob) }
    field :status, type: String, default: 'new' # %w(new pending succ fail ex)
    field :prior, type: Integer, default: 20 #任务处理的优先级,从低到高处理.
    # field :time_elapsed, type: Float
    field :retry_allowed, type: Integer, default: 0
    field :debug, type: Hash

    field :export_type, type: String
    field :cond, type: Hash
    field :export_at, type: Time
    field :download_url, type: String

    belongs_to :merchant

    index status: 1, updated_at: 1
    index({ created_at: 1 }, expire_after_seconds: 3.days)

    class << self
      def fetch_and_start
        # fixme: con-current issue?
        jobs = self.gte(retry_allowed: 0).or(
          {:status.in => ['new', 'fail']},
          {:status => 'pending', :updated_at.lt => 30.seconds.ago}
        ).asc(:prior).all.to_a
        jobs.each do |job|
          job.update(status: 'pending', updated_at: Time.current)
        end
        jobs.each do |job|
          job.start
        end
      end

      def make_job(hash)
        create! hash
      end

      # 供子类任务继承后,调用“立即”任务
      def make_job!(hash)
        make_job(hash.merge(status: 'pending')).start  #fixme: retry_allowed should -1
      end
    end #end class methods

    def start
      time_marked! #测网络耗时
      inc retry_allowed: -1
      perform!
    rescue => ex
      job_fail status: 'ex', debug_doc: ex_debug_info(ex)
    end
    
    def job_succ(status: 'succ', debug_doc: nil)
      _update_status(status, debug_doc)
    end
    
    def job_fail(status: 'fail', debug_doc: nil)
      _update_status(status, debug_doc)
    end

    def _update_status(status, debug_doc)
      r = {status: status, debug: debug_doc}.time_elapsed!(self)
      update r
    end

    def perform!
      if export_type == 'credit_orders'
        export_credit_orders
      elsif export_type == 'tenant_users'
        export_tenant_users
      elsif export_type == 'all_tenants'
        export_all_tenants
      elsif export_type == 'p_export_tenant'
        p_export_tenant
      elsif export_type == 'p_export_platform'
        p_export_platform
      elsif export_type == 'request_log_platform'
        request_log_export
      elsif export_type == 'request_log_tenant'
        request_log_export
      end
      job_succ
    end

    EXPORT_CREDIT_ORDERS = {
      '_id' => '账单id',
      'parent_merchant_short_name' => '父级商户名称',
      'merchant_short_name' => '商户名称',
      'merchant_info.owner_name' => '真实姓名',
      'body' => '账单备注',
      'expire_at' => '当期最后还款日',
      'should_fee' => '当期应缴金额',
      'repay_fee' => '当期已缴金额',
      'surplus_fee' => '当期未缴金额',
      'status' => '当期状态',
      'mch_credit_id' => '自定义编号',
      # 'modify_name' => '修改人姓名',
      # 'modify_reason' => '修改原因',
      # 'modify_created_at' => '修改时间',
    }

    def export_credit_orders
      cond_clone = cond.clone.deep_symbolize_keys
      begin_at = cond_clone.delete(:expire_at_begin) if cond_clone[:expire_at_begin]
      finish_at = cond_clone.delete(:expire_at_finish) if cond_clone[:expire_at_finish]

      cos = CreditOrder.includes(:merchant, :audit_logs).in(merchant_id: merchant.can_use_descendant_ids).where(cond_clone.slice(:order_id, :status, :merchant_id, :parent_merchant_id, :mch_credit_id))

      cos = cos.where(expire_at: { '$gte' => begin_at }) if begin_at
      cos = cos.where(expire_at: { '$lte' => finish_at }) if finish_at

      m = merchant

      fn = "exports/credit_orders_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "应收账单") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_CREDIT_ORDERS.values
          # 20200908 add 需要导出自定义字段
          items = Item::CreditOrder.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id), need_export: true).desc(:sort).all
          title_data = title_data + items.map(&:cn_name) if items.count > 0
          # 添加修改的log信息
          title_data = title_data + ['修改人姓名', '修改原因', '修改时间']
          # 20201019 add 添加导出title前要将商户字眼全部换掉
          pm = m.platform_merchant? ? m : m.platform_merchant
          it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
          title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
          # 添加title
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_CREDIT_ORDERS.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          cos.each do |co|
            if co.audit_logs.count > 0
              co.audit_logs.each_with_index do |al, i|
                if i  == 0
                  data = [
                    co.id,
                    co.parent_merchant_short_name,
                    co.merchant_short_name,
                    co.merchant.dig(:owner, :name),
                    co.body,
                    co.expire_at,
                    (co.total_fee + co[:punish_fee].to_i + co[:break_fee].to_i).to_yuan,
                    (co.repay_fee).to_yuan,
                    (co.surplus_fee).to_yuan,
                    CreditOrder::STATUS[co.status],
                    co.mch_credit_id,
                  ]
                  items.map(&:en_name).each { |en_name| data << co.try(en_name.to_sym) } if items.count > 0
                  data = data + [
                    al.modify_name,
                    al.modify_reason,
                    al.created_at.strftime('%F %T'),
                  ]
                else
                  length = EXPORT_CREDIT_ORDERS.keys.length
                  data = Array.new(length + items.count)
                  data[length - 3] = al.modify_name
                  data[length - 2] = al.modify_reason
                  data[length - 1] = al.created_at.strftime('%F %T')
                end
                sheet.add_row data, types: types, style: styles
              end
            else
              data = [
                co.id,
                co.parent_merchant_short_name,
                co.merchant_short_name,
                co.merchant.dig(:owner, :name),
                co.body,
                co.expire_at,
                (co.total_fee + co[:punish_fee].to_i + co[:break_fee].to_i).to_yuan,
                (co.repay_fee).to_yuan,
                (co.surplus_fee).to_yuan,
                CreditOrder::STATUS[co.status],
                co.mch_credit_id,
              ]
              items.map(&:en_name).each { |en_name| data << co.try(en_name.to_sym) } if items.count > 0
              data = data + [
                '',
                '',
                '',
              ]
              sheet.add_row data, types: types, style: styles
            end
          end
        end
        p.serialize(fn_d)
      end
      size = File.size(fn_d)
      dt = DownloadToken.create! file_name: fn, export_job_id: id
      update(export_at: Time.current, size: size, download_url: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s)
    end

    EXPORT_TENANT_USERS = {
      merchant_id:                   '商户编号',
      business_short_name:           '商户简称',
      created_at:                    '商户创建时间',
      user_id:                       '用户ID',
      user_name:                     '用户登录名',
      mobile:                        '手机号',
      email:                         '邮箱',
      real_name:                     '用户姓名',
      idcard_num:                    '身份证号',
      nick_name:                     '用户昵称',
      user_created_at:               '用户创建时间',
      bind_role:                     '绑定关系角色',
      bind_created_at:               '绑定时间',
    }

    def export_tenant_users
      pm = Merchant.find(merchant_id)
      merchants = pm.descendants
      bindings = MerchantUserBinding.in(merchant_id: pm.descendant_ids).all
      users = User.in(_id: bindings.map(&:user_id).uniq).all
      if pm[:subject].present? && pm[:subject] != 13
        rs = RoleTemplate.in(_id: merchants.pluck(:role_template_id).uniq).all
        is_ecp = false
      else
        is_ecp = true
        rs = Role.in(_id: merchants.pluck(:role_id).uniq).all
      end
      fn = "exports/tenant_users_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户用户关系") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_TENANT_USERS.values
          # 20201019 add 添加导出title前要将商户字眼全部换掉
          it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
          title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_TENANT_USERS.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          merchants.each do |m|
            binds = bindings.select{ |b| b.merchant_id == m.id }.to_a
            if binds.length > 0
              binds.each do |b|
                user = users.select{ |u| u.id == b.user_id }.first
                if user.present?
                  data = [
                    m.id,
                    m.business[:short_name],
                    m.created_at.strftime('%F %T'),
                    user.id,
                    user[:user_name],
                    user[:mobile],
                    user[:email],
                    user[:real_name],
                    user[:idcard_num],
                    user[:nick_name],
                    user.created_at.strftime('%F %T'),
                    rs.select{ |r| r.id == (is_ecp ? m[:role_id] : m[:role_template_id]) }.first.try(:name),
                    b.created_at.strftime('%F %T')
                  ]
                  sheet.add_row data, types: types, style: styles
                end
              end
            end
          end
        end
        p.serialize(fn_d)
      end
      size = File.size(fn_d)
      dt = DownloadToken.create! file_name: fn, export_job_id: id
      update(export_at: Time.current, size: size, download_url: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s)
    end

    EXPORT_ALL_TENANT_MERCHANTS = {
      license_type:                  '商户类型',
      merchant_id:                   '商户编号',
      partner_mch_id:                '自定义编号',
      business_short_name:           '商户简称',
      owner_name:                    '真实姓名',
      owner_idcard_num:              '身份证号',
      corporate_full_name:           '商户全称',
      parent_merchant_id:            '父级商户编号',
      parent_merchant_short_name:    '父级商户简称',
      cmbc_info_acc:                 '虚账号',
      cmbc_info_name:                '虚账号户名',
      business_province:             '省',
      business_urbn:                 '市',
      business_area:                 '区',
      business_address:              '详细地址',
    }
    def export_all_tenants
      m = merchant
      # merchants = merchant.descendants

      t = cond.clone
      start_at = t.delete(:created_at_start) if t && t[:created_at_start]
      end_at = t.delete(:created_at_end) if t && t[:created_at_end]
      _types = t.delete(:_types) if t && t[:_types]

      merchants = m.descendants.includes(:parent).can_use.where(t.to_mg_dot)

      merchants = merchants.where(created_at: { '$gte' => start_at }) if start_at
      merchants = merchants.where(created_at: { '$lte' => end_at }) if end_at
      merchants = merchants.in(_type: _types) if _types

      fn = "exports/all_tenant_merchants_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_ALL_TENANT_MERCHANTS.values
          # 20190619 add 需要导出的自定义字段
          items = Item::Merchant.where(merchant_id: (m.platform_merchant? ? m.id : m[:platform_merchant_id]), need_export: true).desc(:sort).all
          title_data = title_data + items.map(&:cn_name) if items.count > 0
          # 20190605 add 需要实名付款的加一列，是否已配置付款人并且实名
          need_identify = merchants.first.present? && merchants.first.platform_merchant.present? && merchants.first.platform_merchant.try(:merchant_config).try(:[], :need_identify)
          title_data = title_data + ['配置付款人', '已实名'] if need_identify
          # 20201019 add 添加导出title前要将商户字眼全部换掉
          pm = m.platform_merchant? ? m : m.platform_merchant
          it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
          title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_ALL_TENANT_MERCHANTS.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          merchants.each do |m|
            data = [
              Merchant::LICENSE_TYPE[m.license_type],
              m.id,
              m.try(:partner_mch_id),
              m.business[:short_name],
              m.dig(:owner, :name),
              m.dig(:owner, :idcard_num),
              (m.license_type == 3 ? nil : m.dig(:corporate, :full_name)),
              m.parent.id,
              m.parent.business[:short_name],
              m.get_fund_acc,
              m.get_fund_acc_name,
              m.dig(:business, :province),
              m.dig(:business, :urbn),
              m.dig(:business, :area),
              m.dig(:business, :address),
            ]
            # 20190619 add 需要导出的自定义字段
            items.map(&:en_name).each { |en_name| data << m.try(en_name.to_sym) } if items.count > 0
            # 20190605 add 需要实名付款的加一列，是否已配置付款人并且实名
            if need_identify
              data << (m.try(:merchant_config).try(:allow_users).to_a.length > 0 ? '是' : '')
              data << (m.try(:merchant_config).try(:allow_users).to_a.select{ |au| au[:user_ids]&.length.to_i > 0 }.length > 0 ? '是' : '')
            end
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      size = File.size(fn_d)
      dt = DownloadToken.create! file_name: fn, export_job_id: id
      update(export_at: Time.current, size: size, download_url: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s)
    end

    P_EXPORT_TENANT = {
      merchant_id:                   '商户编号',
      business_short_name:           '商户简称',
      corporate_full_name:           '商户全称',
      partner_mch_id:                '自定义编号',
      license_type:                  '营业类型',
      role_id:                       '角色编码',
      arrears:                       '余额允许为负',
      business_type:                 '是否业务级',
      status:                        '状态',
      level_code:                    '层级编号',
      cmbc_info_name:                '子账簿名称',
      cmbc_info_acc:                 '子账簿账号',
      cmbc_info_closed:              '账号状态',
      zt_info_merid:                 '中投二级商户号',
      owner_name:                    '负责人姓名',
      created_at:                    '创建时间',
      updated_at:                    '更新时间',
      parent_id:                     '父级商户编号',
      parent_short_name:             '父级商户简称',
      platform_merchant_id:          '平台商户编号',
      platform_short_name:           '平台商户简称',
    }
    def p_export_tenant
      t = cond.clone
      start_at = t.delete(:created_at_start) if t && t[:created_at_start]
      end_at = t.delete(:created_at_end) if t && t[:created_at_end]
      _types = t.delete(:_types) if t && t[:_types]
      zt_info_merid = t.delete(:zt_info_merid) if t && t[:zt_info_merid]

      m = (t && t[:merchant_id]) ? Merchant.find(t.delete(:merchant_id)) : merchant
      merchants = m.descendants.includes(:parent).can_use.where(t.to_mg_dot)

      merchants = merchants.where(created_at: { '$gte' => start_at }) if start_at
      merchants = merchants.where(created_at: { '$lte' => end_at }) if end_at
      merchants = merchants.in(_type: _types) if _types
      merchants = merchants.where('zt_info.merid' => zt_info_merid) if zt_info_merid

      fn = "exports/p_export_tenant_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = P_EXPORT_TENANT.values
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          P_EXPORT_TENANT.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          merchants.each do |m|
            data = [
              m.id,
              m.dig(:business, :short_name),
              m.dig(:corporate, :full_name),
              m.try(:partner_mch_id),
              Merchant::LICENSE_TYPE[m.try(:license_type).to_i],
              m.role_id,
              (m.arrears ? '是' : '否'),
              (m.try(:business_type) ? '是' : '否'),
              Merchant::STATUS[m.status],
              m.level_code,
              m.get_fund_acc,
              m.get_fund_acc_name,
              (m.try(:cmbc_info) ? (m.cmbc_info[:closed] ? '是' : '否') : nil),
              (m.try(:zt_info) ? m.zt_info[:merid] : nil),
              m.dig(:owner, :name),
              m.created_at.strftime('%F %T'),
              m.updated_at.strftime('%F %T'),
              m.parent_id,
              m.parent.dig(:business, :short_name),
              m.platform_merchant_id,
              m.platform_merchant.dig(:business, :short_name),
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      size = File.size(fn_d)
      dt = DownloadToken.create! file_name: fn, export_job_id: id
      update(export_at: Time.current, size: size, download_url: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s)
    end

    P_EXPORT_PLATFORM = {
      merchant_id:                   '商户编号',
      business_short_name:           '商户简称',
      corporate_full_name:           '商户全称',
      license_type:                  '营业类型',
      role_id:                       '角色编码',
      status:                        '状态',
      level_code:                    '层级编号',
      owner_name:                    '负责人姓名',
      created_at:                    '创建时间',
      updated_at:                    '更新时间',
      parent_id:                     '父级商户编号',
      parent_short_name:             '父级商户简称',
      partner_merchant_id:           '对应分行编号',
      partner_short_name:            '对应分行简称',
      config_mini_appid:             '小程序appid',
      industry_template_in_name:     '行业模板内部名称',
      cmbc_config_ecp_merchant_num:  '分销易商户号',
      cmbc_config_sign_no:           '分销易签约编码',
      cmbc_config_account_number:    '分销易银行账号',
      cmbc_config_bank_branch:       '分销易银行开户行',
    }
    def p_export_platform
      t = cond.clone
      start_at = t.delete(:created_at_start) if t && t[:created_at_start]
      end_at = t.delete(:created_at_end) if t && t[:created_at_end]
      _types = t.delete(:_types) if t && t[:_types]

      m = (t && t[:merchant_id]) ? Merchant.find(t.delete(:merchant_id)) : merchant
      merchants = m.descendants.includes(:parent, :merchant_config).can_use.where(t.to_mg_dot)

      merchants = merchants.where(created_at: { '$gte' => start_at }) if start_at
      merchants = merchants.where(created_at: { '$lte' => end_at }) if end_at
      merchants = merchants.in(_type: _types) if _types

      its = IndustryTemplate.in(id: merchants.pluck(:industry_template_id).uniq.to_a).all

      fn = "exports/p_export_platform_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = P_EXPORT_PLATFORM.values
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          P_EXPORT_PLATFORM.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          merchants.each do |m|
            data = [
              m.id,
              m.dig(:business, :short_name),
              m.dig(:corporate, :full_name),
              Merchant::LICENSE_TYPE[m.try(:license_type).to_i],
              m.role_id,
              Merchant::STATUS[m.status],
              m.level_code,
              m.dig(:owner, :name),
              m.created_at.strftime('%F %T'),
              m.updated_at.strftime('%F %T'),
              m.parent_id,
              m.parent.dig(:business, :short_name),
              m.partner_parent.try(:id),
              m.partner_parent.dig(:business, :short_name),
              m.merchant_config.try(:mini_appid),
              its.select{ |it| it.id == m.try(:industry_template_id) }.first.try(:in_name),
              (m.try(:cmbc_config) ? m.cmbc_config[:ecp_merchant_num] : nil),
              (m.try(:cmbc_config) ? m.cmbc_config[:sign_no] : nil),
              (m.try(:cmbc_config) ? m.cmbc_config[:ecp_account_number] : nil),
              (m.try(:cmbc_config) ? m.cmbc_config[:ecp_bank_branch] : nil),
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      size = File.size(fn_d)
      dt = DownloadToken.create! file_name: fn, export_job_id: id
      update(export_at: Time.current, size: size, download_url: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s)
    end

    REQUEST_LOG_EXPORT = {
      merchant_id:                   '商户编号',
      business_short_name:           '商户简称',
    }
    def request_log_export
      t = cond.clone

      dt_rng = Time.at(t.delete(:request_at_start).to_i)..Time.at(t.delete(:request_at_end).to_i)
      qable = RequestLog.where(request_at: dt_rng).where(t || {})

      if export_type == 'request_log_platform'
        qable = qable.distinct(:platform_merchant_id).compact_blank
      else
        qable = qable.distinct(:merchant_id).compact_blank
      end
      update! log_count: qable.count

      merchants = Merchant.in(_id: qable).map{ |m| [m.id, m.dig(:business, :short_name)] }.to_h

      fn = "exports/request_log_platform_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = REQUEST_LOG_EXPORT.values
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          REQUEST_LOG_EXPORT.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          qable.each do |d|
            data = [
              d,
              merchants[d],
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      size = File.size(fn_d)
      dt = DownloadToken.create! file_name: fn, export_job_id: id
      update(export_at: Time.current, size: size, download_url: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s)
    end

  end
end
