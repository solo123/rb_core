#frozen_string_literal: true

module Ns
  class Url_Cms_CreditOrders < AppBase

    before do
      login_required!
    end

    # 创建多条赊销单
    post '/multi_create' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      halt_err :periods_err unless @t[:repay_periods].length == @t[:periods]
      m = curr_merchant.descendants.find(params[:merchant_id])

      @t[:periods].times do |i|
        CreditOrder.create!({
          merchant_id: m.id,
          total_fee: @t[:repay_periods][i][2],
          start_at: @t[:repay_periods][i][0],
          expire_at: @t[:repay_periods][i][1],
          body: @t[:body]
        })
      end

      halt_ok
    end

    # 创建多条赊销单的回显
    get '/multi_show' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      m = curr_merchant.descendants.find(params[:merchant_id])
      cos = CreditOrder.where(merchant_id: m.id).all
      
      halt_ok data: {
        total_count: cos.count,
        total_pay_fee: cos.map(&:total_fee).inject(&:+),
        body: cos.first.body,
        repay_periods: cos.map{ |co| [co.id, co.start_at, co.expire_at, co.total_fee, co.repay_fee, co.surplus_fee, co.reduct_fee, co.status, co.reduct_memo] },
        surplus_count: cos.select{ |co| co.status == -1 }.count,
        total_surplus_fee: cos.select{ |co| co.status == -1 }.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
        curr_status: cos.select{ |co| co.start_at <= Date.current && co.expire_at >= Date.current }.first&.status
      }
    end

    # 平台额度核销
    post '/platform_balance_pay' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      co = CreditOrder.find(@t[:credit_order_id])
      check_is_internal(co[:merchant_id])
      halt_err :status_err if co.surplus_fee == 0
      co.settle_credit(co.surplus_fee)
      halt_ok
    end

    # 额度核销
    post '/balance_pay' do
      halt_err :curr_not_tenant unless curr_merchant.tenant_merchant?
      halt_err :fee_err if @t[:fee] <= 0

      if @t[:credit_order_id]
        co = CreditOrder.where(merchant_id: curr_mid).find(@t[:credit_order_id])
        ba = BalanceAccount.find_or_create_by!(account_type: 1, merchant_id: curr_mid)
        halt_err :balance_limit if @t[:fee] > ba.balance
        halt_err :fee_err if @t[:fee] > co.surplus_fee
        # ba_log = BalanceAccount.log(
        #   biz_id: co.id,
        #   biz_type: 14,
        #   amount: -@t[:fee],
        #   trade_at: Time.current,
        #   merchant_id: co.merchant_id,
        #   account_type: 5
        # )
        co.settle_credit(@t[:fee])
      elsif @t[:credit_order_ids]
        cos = CreditOrder.where(merchant_id: curr_mid).in(_id: @t[:credit_order_ids]).asc(:expire_at).all
        ba = BalanceAccount.find_or_create_by!(account_type: 1, merchant_id: curr_mid)
        total_surplus_fee = cos.inject(0){ |sum, co| sum + co.surplus_fee }
        halt_err :balance_limit if @t[:fee] > ba.balance
        halt_err :fee_err if @t[:fee] != total_surplus_fee
        # ba_log = BalanceAccount.log(
        #   biz_id: cos.map(&:_id),
        #   biz_type: 14,
        #   amount: -@t[:fee],
        #   trade_at: Time.current,
        #   merchant_id: curr_mid,
        #   account_type: 5
        # )
        cos.each { |co| co.settle_credit(co.surplus_fee) }
      end

      halt_ok
    end

    # 合并支付
    # 注意：合并不能使用转账支付，只能使用pay_order
    # 如需创建pay_order，传入金额和credit_order_ids: []，作为核销标识
    post '/merge' do
      halt_err :curr_not_tenant unless curr_merchant.tenant_merchant?

      cos = CreditOrder.where(merchant_id: curr_mid, status: -1).in(_id: @t[:credit_order_ids]).asc(:expire_at).all.to_a
      total_surplus_fee = cos.inject(0){ |sum, co| sum + co.surplus_fee }

      if total_surplus_fee == 0
        cos.each { |co| co.settle_credit(co.surplus_fee) }
        merge_result = 0
      elsif total_surplus_fee > 0
        merge_result = 1
      else
        plus_fee = 0
        cos.select { |co| co.total_fee > 0 }.each do |co|
          plus_fee += co.surplus_fee
          co.settle_credit(co.surplus_fee)
        end
        cos.select { |co| co.total_fee < 0 }.each do |co|
          if -(co.surplus_fee) == plus_fee
            co.settle_credit(co.surplus_fee)
            break
          elsif -(co.surplus_fee) < plus_fee
            plus_fee = plus_fee + co.surplus_fee
            co.settle_credit(co.surplus_fee)
          else
            co.settle_credit(-plus_fee) if plus_fee > 0
            break
          end
        end
        merge_result = -1
      end

      halt_ok data: { merge_result: merge_result, total_surplus_fee: total_surplus_fee, credit_order_ids: cos.map(&:_id) }
    end

    # 小程序展示目前还欠钱的账单，当期账单及往期已逾期账单
    get '/already_arrears' do
      halt_err :curr_not_tenant unless curr_merchant.tenant_merchant?

      cos = CreditOrder.where(merchant_id: curr_mid, status: -1).lte(start_at: Date.current).desc(:expire_at)
      halt_ok data: cos
    end

    # 应收账单汇总，租车主页
    get '/co_summary' do
      # halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      cos = CreditOrder.in(merchant_id: curr_merchant.can_use_descendant_ids, status: [-1, 0]).where(:expire_at.gte => Date.current.beginning_of_month, :expire_at.lte => Date.current.end_of_month).all

      halt_ok data: {
        total_fee: cos.map(&:total_fee).inject(0){ |sum, x| sum + x },
        total_repay_fee: cos.map(&:repay_fee).inject(0){ |sum, x| sum + x },
        total_surplus_fee: cos.select{ |co| co.status == -1 }.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
        total_reduct_fee: cos.map(&:reduct_fee).inject(0){ |sum, x| sum + x },
        warn_count: CreditOrder.in(merchant_id: curr_merchant.can_use_descendant_ids).where(:expire_at.gte => Date.current.beginning_of_month, :expire_at.lte => Date.current.end_of_month, status: -1).or(CreditOrder.warn_rule).count,
        over_count: cos.select{ |co| co.status == -1 && co.expire_at < Date.current }.count,
      }
    end

    # 预警和逾期账单数量，租车主页
    get '/abnormal_count' do
      # halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      cos = CreditOrder.in(merchant_id: curr_merchant.can_use_descendant_ids)
      halt_ok data: {
        warn_count: cos.where(status: -1).or(CreditOrder.warn_rule).count,
        over_count: cos.where(status: -1, :expire_at.lt => Date.current).count,
      }
    end

    # 贷易还应收账单汇总
    get '/dyh_co_summary' do
      # halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      cos = CreditOrder.in(merchant_id: curr_merchant.can_use_descendant_ids, status: [-1, 0]).where(:expire_at.gte => Date.current.beginning_of_month, :expire_at.lte => Date.current.end_of_month).all

      halt_ok data: {
        total_fee: cos.map(&:total_fee).inject(0){ |sum, x| sum + x },
        total_repay_fee: cos.map(&:repay_fee).inject(0){ |sum, x| sum + x },
        total_surplus_fee: cos.select{ |co| co.status == -1 }.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
        total_reduct_fee: cos.map(&:reduct_fee).inject(0){ |sum, x| sum + x },
        over_merchant_count: cos.select{ |co| co.status == -1 && co.expire_at < Date.current }.map(&:merchant_id).uniq.count,
        over_total_fee: cos.select{ |co| co.status == -1 && co.expire_at < Date.current }.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
      }
    end

    # 应收账单汇总，贷易还首页
    get '/dyh_index_co_summary' do
      cos = CreditOrder.in(merchant_id: curr_merchant.can_use_descendant_ids, status: [-1, 0])
      today_cos = cos.where(:expire_at => Date.today).all
      month_cos = cos.where(:expire_at.gte => Date.current.beginning_of_month, :expire_at.lte => Date.current.end_of_month).all

      halt_ok data: {
        today_surplus_fee: today_cos.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
        month_surplus_fee: month_cos.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
        today_repay_fee: today_cos.map(&:repay_fee).inject(0){ |sum, x| sum + x },
        month_repay_fee: month_cos.map(&:repay_fee).inject(0){ |sum, x| sum + x },
        today_add_total_fee: cos.where(:created_at.gte => Time.current.beginning_of_day, :created_at.lte => Time.current.end_of_day).map(&:total_fee).inject(0){ |sum, x| sum + x },
        month_add_total_fee: cos.where(:created_at.gte => Date.current.beginning_of_month.beginning_of_day, :created_at.lte => Date.current.end_of_month.end_of_day).map(&:total_fee).inject(0){ |sum, x| sum + x },
        over_merchant_count: cos.select{ |co| co.status == -1 && co.expire_at < Date.current }.map(&:merchant_id).uniq.count,
        over_surplus_fee: cos.select{ |co| co.status == -1 && co.expire_at < Date.current }.map(&:surplus_fee).inject(0){ |sum, x| sum + x },
      }
    end

    # 创建
    post '/?' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      @t[:start_at] ||= Date.current
      @t[:merchant_id] = m.id
      co = CreditOrder.create!(@t)
      halt_ok data: co
    end

    # 导入账单 货拉拉用
    post '/import_for_hll' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      errs = []
      idx = 0
      datas = []
      CSV.foreach(@t[:csv_file][:tempfile], encoding: "GBK:UTF-8") do |row|
        if idx == 0
          idx += 1
          next
        end
        m = curr_merchant.descendants.or({ 'owner.idcard_num' => row[0].sub('`', '') }, { _id: row[0].sub('`', '') }).first
        if m.blank?
          errs << "第#{ idx }行身份证或商户号无匹配"
          idx += 1
          next
        end
        data = {
          merchant_id: m.id,
          total_fee: row[1].sub('`', '').to_cent,
          start_at: Date.current,
          expire_at: row[2].sub('`', ''),
          body: row[3].to_s.sub('`', ''),
          status: -1
        }
        datas << data
        idx += 1
        if idx > 200
          errs << '不能超过200行数据'
          break
        end
      end

      if errs.empty?
        datas.each { |d| CreditOrder.create!(d) }
        halt_ok
      else
        halt_err(msg: errs)
      end
    end

    # 导入模板
    post '/import_template' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      pm = curr_merchant.platform_merchant? ? curr_merchant : curr_merchant.platform_merchant
      it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
      headers = ['身份证号码/商户编号','到期日','账单金额','账单说明','自定义账单编号']
      headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
      if @t[:xlsx].present?
        csv_fn = "export_csvs/import_credit_orders_tpl_#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "导入模板") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            sheet.add_row headers, style: title
          end
          p.serialize(fn_d)
        end
      else
        csv_fn = "export_csvs/import_credit_orders_tpl_#{ nonce_str }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        CSV.create_with_bom(fn_d) { |csv| csv << headers }
      end
      dt = DownloadToken.create! file_name: csv_fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 导入账单，xlsx
    post '/import_with_xlsx' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      errs = []
      idx = 0
      datas = []
      workbook = Roo::Spreadsheet.open(@t[:csv_file][:tempfile].path)
      worksheets = workbook.sheets
      worksheets.each do |worksheet|
        workbook.sheet(worksheet).each do |r|
          row = r.map { |cell| cell.to_s }
          if row.length != 5
            errs = ["导入格式不对，请按照模板填写"]
            break
          end
          if idx > 200
            errs = ["导入数据太大，不能超过200条"]
            break
          end
          if idx != 0
            m = curr_merchant.descendants.or({ 'owner.idcard_num' => row[0] }, { _id: row[0] }).first
            if m.blank?
              errs << "第#{ idx }行身份证或商户号无匹配"
              idx += 1
              next
            end

            if errs.empty?
              data = {
                merchant_id: m.id,
                total_fee: row[2].sub('`', '').to_cent,
                mch_credit_id: row[4].sub('`', ''),
                start_at: Date.current,
                expire_at: row[1].sub('`', ''),
                body: row[3].sub('`', ''),
                status: (@t[:status] || -1)
              }
              datas << data
            end
          end
          idx += 1
        end
      end

      if errs.empty?
        datas.each { |d| CreditOrder.create!(d) }
        halt_ok
      else
        halt_err(msg: errs)
      end
    end

    # 导入账单 新供销用
    post '/import' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      errs = []
      idx = 0
      datas = []
      CSV.foreach(@t[:csv_file][:tempfile], encoding: "GBK:UTF-8") do |row|
        if idx == 0
          idx += 1
          next
        end
        m = curr_merchant.descendants.or({ 'owner.idcard_num' => row[0].sub('`', '') }, { _id: row[0].sub('`', '') }).first
        if m.blank?
          errs << "第#{ idx }行身份证或商户号无匹配"
          idx += 1
          next
        end
        data = {
          merchant_id: m.id,
          total_fee: row[2].sub('`', '').to_cent,
          mch_credit_id: row[4].sub('`', ''),
          start_at: Date.current,
          expire_at: row[1].sub('`', ''),
          body: row[3].sub('`', ''),
          status: (@t[:status] || -1)
        }
        datas << data
        idx += 1
        if idx > 200
          errs << '不能超过200行数据'
          break
        end
      end

      if errs.empty?
        datas.each { |d| CreditOrder.create!(d) }
        halt_ok
      else
        halt_err(msg: errs)
      end
    end

    # 审核账单状态为初始化，即生效
    put '/audit' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      if @t[:id]
        co = CreditOrder.find(@t[:id])
        halt_err :status_err if co.status != -2
        co.update!(status: -1)
      elsif @t[:ids]
        cos = CreditOrder.in(_id: @t[:ids]).all
        statuses = cos.map(&:status).uniq
        halt_err :status_err unless statuses.length == 1 && statuses.first == -2
        cos.update_all(status: -1)
      end
      halt_ok
    end

    # 更新减免字段
    # 暂时废弃，原来用于租赁e，现在无人用，且有bug
    put '/:id/reduct' do |id|
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      co = CreditOrder.find(id)
      # co.inc(reduct_fee: @t[:reduct_fee])
      halt_err :fee_err if @t[:reduct_fee] > co.surplus_fee
      status =  @t[:reduct_fee] == co.surplus_fee ? 0 : -1
      reduct_fee = co.reduct_fee + @t[:reduct_fee]
      co.update!(reduct_fee: reduct_fee, reduct_memo: @t[:reduct_memo], status: status)
      halt_ok
    end

    # 多条取消
    put '/multi_cancel' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      CreditOrder.where(merchant_id: m.id, status: -1).each do |co|
        co.update!(status: 3)
      end
      halt_ok
    end

    # 取消
    put '/cancel' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      co = CreditOrder.find(@t[:id])
      co.update!(status: 3)
      halt_ok
    end

    # # 入驻商户的汇总
    # get '/sub_summary' do
    #   halt_err :curr_not_tenant unless curr_merchant.tenant_merchant?

    #   qable = CreditOrder.where(merchant_id: curr_mid)

    #   halt_ok data: {
    #     total_surplus_fee: qable.where(status: -1).map(&:surplus_fee).inject(0){ |sum, x| sum + x },
    #     surplus_count: qable.where(status: -1).count,
    #     over_count: qable.where(status: -1).lt(expire_at: Date.current).count
    #   }
    # end

    # # 赊销主界面汇总
    # get '/summary' do
    #   halt_err :curr_not_platform unless curr_merchant.platform_merchant?

    #   qable = CreditOrder.in(merchant_id: curr_merchant.can_use_descendant_ids)
    #   qable2 = CreditOrderRecord.in(merchant_id: curr_merchant.can_use_descendant_ids)

    #   halt_ok data: {
    #     total_surplus_fee: qable.where(status: -1).map(&:surplus_fee).inject(0){ |sum, x| sum + x },
    #     order_count: qable.count,
    #     merchant_count: qable.distinct(:merchant_id).count,
    #     curr_month_fee: qable2.where(created_at: { '$gte' => Date.today.beginning_of_month }).pluck(:repay_fee).inject(0){ |sum, x| sum + x },
    #     last_month_fee: qable2.where(created_at: { '$gte' => Date.today.beginning_of_month.prev_month, '$lte' => Date.today.beginning_of_month }).pluck(:repay_fee).inject(0){ |sum, x| sum + x },
    #     total_fee: qable.pluck(:total_fee).inject(0){ |sum, x| sum + x }
    #   }
    # end

    # # 最近归还账款
    # post '/recent_records' do
    #   mids = curr_merchant.merchant_config.desc == 1 ? curr_merchant.descendant_ids : [curr_mid]

    #   qable = CreditOrderRecord.in(merchant_id: mids).where(@t)
    #   halt_ok data: page_by_created_at(qable)
    # end

    # 查询账单（平台用）或者分公司用
    post '/search' do
      # halt_err :curr_not_platform unless curr_merchant.platform_merchant?

      if @t && @t[:merchant_id]
        check_is_internal(@t[:merchant_id])
        m = Merchant.find(@t.delete(:merchant_id))
      else
        m = curr_merchant
      end

      begin_at = @t.delete(:expire_at_begin) if @t && @t[:expire_at_begin]
      finish_at = @t.delete(:expire_at_finish) if @t && @t[:expire_at_finish]
      statuses = @t.delete(:statuses) if @t && @t[:statuses]

      qable = CreditOrder.includes(:merchant).in(merchant_id: (m.can_use_descendant_ids << m.id)).where(@t || {})

      qable = qable.where(expire_at: { '$gte' => begin_at }) if begin_at
      qable = qable.where(expire_at: { '$lte' => finish_at }) if finish_at
      qable = qable.where(status: { '$in' => statuses }) if statuses

      halt_ok data: page_by_custom(qable).map{ |co| co.as_json.merge({ merchant_info: co.merchant.basic_info }) }
    end

    # 导出账单（平台用）
    post '/export' do
      cond = @t&.slice(:order_id, :status, :merchant_id, :parent_merchant_id, :mch_credit_id, :expire_at_begin, :expire_at_finish).to_h
      ExportJob.make_job(export_type: 'credit_orders', merchant_id: curr_mid, user_id: curr_uid, cond: cond)
      halt_ok
    end

    # 查询账单（入驻用）
    post '/tenant_search' do
      halt_err :curr_not_tenant unless curr_merchant.tenant_merchant?

      qable = CreditOrder.where(merchant_id: curr_mid).where(@t)

      halt_ok data: page_by_custom(qable)
    end

    # 查询单条赊销
    get '/:id' do |id|
      co = CreditOrder.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(co[:merchant_id])
      halt_ok data: co
    end

    # # 查询单条的流水记录
    # get '/:id/records' do |id|
    #   halt_ok data: CreditOrder.find(id).credit_order_records
    # end

    # 查看分销易子账号信息
    get '/:id/ecp_info' do |id|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(id)
      m = Merchant.find(id)
      if m.try(:cmbc_info)
        halt_ok data: m.cmbc_info
      else
        doc = CmbcUtils.test001(m)
        resp = doc[:resp_doc]
        if resp['respCode'] == '0000'
          m.reload
          halt_ok data: m.cmbc_info
        else
          halt_err msg: "#{ resp['respCode'] }, #{ resp['respDesc'] }"
        end
      end
    end

    # 更改状态
    put '/edit_status' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      co = CreditOrder.where(merchant_id: m.id).find(@t[:_id])
      halt_err :status_err unless @t[:status].in?([0, 3]) # 只能改已结清或者取消
      co.update!({ status: @t[:status], other_channel: @t[:other_channel] }.compact_blank)
      audit = @t.slice(:status, :modify_name, :modify_reason).merge(user_id: curr_uid)
      co.audit_logs.create!(audit, AuditLog::CreditOrder)

      halt_ok
    end

    # 多条账单更改状态，不限制入驻商户，只要在同一个平台商户内
    post '/batch_edit_status' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      mids = curr_merchant.descendant_ids

      halt_err :status_err unless @t[:status].in?([0, 3]) # 只能改已结清或者取消

      audit = @t.slice(:status, :modify_name, :modify_reason).merge(user_id: curr_uid)
      CreditOrder.where(:merchant_id.in => mids, :_id.in => @t[:ids], status: -1).each do |co|
        co.update!(status: @t[:status])
        co.audit_logs.create!(audit, AuditLog::CreditOrder)
      end
      halt_ok
    end

    # 针对多个入驻商户的账单更改状态，限制同一平台下
    post '/some_tenant_edit_status' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      mids = curr_merchant.descendants.in(_id: @t[:merchant_ids]).pluck(:_id)

      halt_err :status_err unless @t[:status].in?([0, 3]) # 只能改已结清或者取消

      audit = @t.slice(:status, :modify_name, :modify_reason).merge(user_id: curr_uid)
      CreditOrder.where(:merchant_id.in => mids, status: -1).each do |co|
        co.update!(status: @t[:status])
        co.audit_logs.create!(audit, AuditLog::CreditOrder)
      end
      halt_ok
    end

    # 针对同一平台下所有入驻商户的账单更改状态
    post '/all_tenant_edit_status' do
      pooul_user_only!
      mids = PlatformMerchant.find(params[:merchant_id]).descendant_ids

      halt_err :status_err unless @t[:status].in?([0, 3]) # 只能改已结清或者取消

      audit = @t.slice(:status, :modify_name, :modify_reason).merge(user_id: curr_uid)
      CreditOrder.where(:merchant_id.in => mids, status: -1).each do |co|
        co.update!(status: @t[:status])
        co.audit_logs.create!(audit, AuditLog::CreditOrder)
      end
      halt_ok
    end

    # 查看更改状态记录
    get '/:id/audit_logs' do |id|
      co = CreditOrder.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(co[:merchant_id])
      halt_ok data: co.audit_logs
    end

    # # 查看日志
    # post '/logs/search' do
    #   m = Merchant.find(params[:merchant_id])
    #   if m.merchant_config.desc == 1
    #     mids = m.descendant_ids
    #   else
    #     mids = [m.id]
    #   end

    #   start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
    #   end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]

    #   qable = CreditOrderLog.includes(:credit_order).in(merchant_id: mids).where(@t).or(
    #     { merchant_short_name: /#{ @t[:regex] }/ },
    #     { merchant_id: /#{ @t[:regex] }/ },
    #     { total_fee: /#{ @t[:regex] }/ }
    #   )

    #   qable = qable.where(created_at: { '$gte' => start_at }) if start_at
    #   qable = qable.where(created_at: { '$lte' => end_at }) if end_at

    #   halt_ok data: page_by_created_at(qable)
    # end

    # # 查看日志单条
    # get '/logs/:id' do |id|
    #   halt_ok data: CreditOrderLog.includes(:credit_order).find(id)
    # end

    # 自定义备注更新
    put '/:id/items' do |id|
      co = CreditOrder.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(co[:merchant_id])

      fields = Item::CreditOrder.where(merchant_id: co[:platform_merchant_id])
      fields.each do |f|
        if f[:params_control] && @t[f[:en_name].to_sym].present?
          ps = f[:parameters].to_a
          if co[f[:en_name].to_sym].blank?
            halt_err :params_is_control if @t[f[:en_name].to_sym] != ps[0]
          else
            i = ps.index(co[f[:en_name].to_sym])
            if i.present? && ps[i + 1].present?
              halt_err :params_is_control if @t[f[:en_name].to_sym] != ps[i + 1]
            else
              halt_err :params_is_end
            end
          end
        end
      end
      co.update @t.slice(*fields.map{ |f| f[:en_name].to_sym })

      halt_ok
    end

  end
end
