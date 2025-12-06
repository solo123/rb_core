# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_PooulBills < AppBase
    before do
      login_required!

      # @mids = params[:desc] == '1' ? Merchant.find(params[:merchant_id]).descendant_ids : [params[:merchant_id]]
      # 下面两个查看详情的接口，不传merchant_id
      if params[:merchant_id]
        # if poc_merchant.merchant_config.desc == 1
        if params[:desc] == '2'
          if curr_merchant.tenant_merchant? && !curr_merchant.platform_merchant.merchant_config.try(:history_data)
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids, end_at: nil).pluck(:level_code)
          else
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids).pluck(:level_code)
          end
          @lcs = @lcs + LevelCodeHistory.where(merchant_id: params[:merchant_id]).pluck(:level_code)
        elsif params[:desc] == '1'
          if curr_merchant.tenant_merchant? && !curr_merchant.platform_merchant.merchant_config.try(:history_data)
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids, end_at: nil).pluck(:level_code)
          else
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids).pluck(:level_code)
          end
        else
          @lcs = LevelCodeHistory.where(merchant_id: params[:merchant_id]).pluck(:level_code)
        end
      end

      # if curr_merchant.platform_merchant?
      #   @allow_prefix = 'platform_'
      #   @deny_prefix  = 'tenant_'
      # else
      #   @allow_prefix = 'tenant_'
      #   @deny_prefix  = 'platform_'
      # end
    end

    # 某个商户的今日汇总和本月汇总，注意这里的desc为1
    get '/merchant_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      data = Hash.new(0)
      # 计算今日
      dt = Date.current
      CurrentSummary.where(:level_code.in =>  @lcs, w_date: dt).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            data[:today_total_fee] += v2 if k2 == 'total_fee'
            data[:today_order_count] += v2 if k2 == 'order_count'
            data[:curr_month_total_fee] += v2 if k2 == 'total_fee'
            data[:curr_month_order_count] += v2 if k2 == 'order_count'
          end if k == 'total'
        end
      end
      # 网银转账不会记到current_summary，所以今日要加上
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            data[:today_total_fee] += v2 if k2 == 'total_fee'
            data[:today_order_count] += v2 if k2 == 'order_count'
            data[:curr_month_total_fee] += v2 if k2 == 'total_fee'
            data[:curr_month_order_count] += v2 if k2 == 'order_count'
          end if k == 'cmbc_fund'
        end
      end
      # 如果不是月初第一天，需要计算1号到昨天为止的数据
      ta = Date.current.beginning_of_month
      if Date.current != ta
        tb = Date.yesterday
        dt = ta..tb
        PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt).each do |d|
          d.summary.each do |k, v|
            v.each do |k2, v2|
              data[:curr_month_total_fee] += v2 if k2 == 'total_fee'
              data[:curr_month_order_count] += v2 if k2 == 'order_count'
            end if k == 'total'
          end
        end
      end

      halt_ok data: data
    end

    # 简易的汇总
    get '/single_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      data = Hash.new { |h, k| h[k] = Hash.new(0) }
      # 计算今日
      dt = Date.current
      CurrentSummary.where(:level_code.in =>  @lcs, w_date: dt).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            data[:today][:total_fee] += v2 if k2 == 'total_fee'
            data[:today][:order_count] += v2 if k2 == 'order_count'
          end if k == 'total'
        end
      end
      # 网银转账不会记到current_summary，所以今日要加上
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            data[:today][:total_fee] += v2 if k2 == 'total_fee'
            data[:today][:order_count] += v2 if k2 == 'order_count'
          end if k == 'cmbc_fund'
        end
      end
      # 计算昨日
      dt = Date.yesterday
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            data[:yesterday][:total_fee] += v2 if k2 == 'total_fee'
            data[:yesterday][:order_count] += v2 if k2 == 'order_count'
          end if k == 'total'
        end
      end

      halt_ok data: data
    end

    # 查询对应的交易额汇总，按日期传
    post '/date_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])

      data = {
        total_income: 0,
        total_expend: 0,
        order_count: 0,
      }
      dt_rng = params[:date_start].to_date..params[:date_end].to_date
      if dt_rng.include?(Date.current) && dt_rng.include?(Date.yesterday)
        dt1 = Date.yesterday..Date.current
        if params[:date_start].to_date == Date.yesterday
          dt2 = []
        else
          dt2 = params[:date_start].to_date...Date.yesterday
        end
      elsif dt_rng.include?(Date.yesterday)
        dt1 = Date.yesterday
        if params[:date_start].to_date == Date.yesterday
          dt2 = []
        else
          dt2 = params[:date_start].to_date...Date.yesterday
        end
      elsif dt_rng.include?(Date.current)
        dt1 = Date.current
        dt2 = []
      else
        dt1 = []
        dt2 = dt_rng
      end
      # 今日+昨日
      if dt1.present?
        CurrentSummary.where(:level_code.in =>  @lcs, w_date: dt1).each do |d|
          d.summary.each do |k, v|
            v.each do |k2, v2|
              data[:total_income] += v2 if k2 == 'total_fee'
              data[:total_expend] += v2 if k2 == 'total_refund_fee'
              data[:order_count] += v2 if k2 == 'order_count'
            end if k == 'total'
          end
        end
        # 网银转账不会记到current_summary，所以今日要加上
        PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt1).each do |d|
          d.summary.each do |k, v|
            v.each do |k2, v2|
              data[:total_income] += v2 if k2 == 'total_fee'
              data[:total_expend] += v2 if k2 == 'total_refund_fee'
              data[:order_count] += v2 if k2 == 'order_count'
            end if k == 'total'
          end
        end
      end
      # 往期
      if dt2.present?
        PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt2).each do |d|
          d.summary.each do |k, v|
            v.each do |k2, v2|
              data[:total_income] += v2 if k2 == 'total_fee'
              data[:total_expend] += v2 if k2 == 'total_refund_fee'
              data[:order_count] += v2 if k2 == 'order_count'
            end if k == 'total'
          end
        end
      end

      halt_ok data: data
    end

    # ?merchant_id=5399355381712172&bill_date=20180627
    # 5399355381712172-20180630.gzip
    get '/download_by_date' do
      m = poc_merchant
      dt = params[:bill_date].to_date
      zip_fn = "#{m.id}-#{dt.to_ymd_str}.zip"
      target = PooulDailyBillSummary::ZIP_DIR + zip_fn

      # File.exists?(target) ? x_sendfile(zip_fn) : halt(404, 'bill_not_exits_yet')
      # File.exists?(target) ? x_sendfile(zip_fn) : halt(404, 'bill_not_exits_yet')

      halt_err(:bill_not_exits_yet) unless File.exists?(target)

      d = DownloadToken.create! file_name: zip_fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % d.id.to_s
    end

    # ?merchant_id=***&month='201806'&desc=1
    get '/day_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      dt_rng = (params[:month] + '01').to_date.all_month

      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      # PooulDailyBillSummary.where(:merchant_id.in =>  @mids, w_date: dt_rng).desc(:w_date).each do |d|
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            # next if k2[@deny_prefix]
            # if k2[@allow_prefix]
            #   k2 = +k2.to_s
            #   k2[@allow_prefix] = ''
            # end

            s[d.w_date.to_s][k.tr('_', '.')][k2] += v2
          end
        end
      end
      halt_ok data: s
    end

    # ?merchant_id=***&year='2018'&desc=1
    get '/month_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      dt_rng = (params[:year] + '0101').to_date.all_year

      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      # PooulDailyBillSummary.where(:merchant_id.in =>  @mids, w_date: dt_rng).desc(:w_date).each do |d|
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            # next if k2[@deny_prefix]
            # if k2[@allow_prefix]
            #   k2 = +k2.to_s
            #   k2[@allow_prefix] = ''
            # end

            s[d.w_date.to_s.first(7)][k.tr('_', '.')][k2] += v2
          end
        end
      end
      halt_ok data: s
    end

    get '/query_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      dt_rng = params[:date_start].to_date..params[:date_end].to_date

      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      # PooulDailyBillSummary.where(:merchant_id.in =>  @mids, w_date: dt_rng).desc(:w_date).each do |d|
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            # next if k2[@deny_prefix]
            # if k2[@allow_prefix]
            #   k2 = +k2.to_s
            #   k2[@allow_prefix] = ''
            # end

            s["#{ params[:date_start] },#{ params[:date_end] }"][k.tr('_', '.')][k2] += v2
          end
        end
      end
      halt_ok data: s
    end

    EXPORT_QUERY_SUMMARY_CSV = {
      date:                  '日期/类型',
      order_count:           '总订单笔数(笔)',
      total_fee:             '总交易金额(元) ',
      total_trade_fee:       '结算手续费总金额(元)',
      total_settle_fee:      '应结算金额(元)',
      total_refund_fee:      '总退款金额(元)',
      amount_settle_fee:     '实际结算金额(元)',
    }

    get '/export_query_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      dt_rng = params[:date_start].to_date..params[:date_end].to_date

      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      # PooulDailyBillSummary.where(:merchant_id.in =>  @mids, w_date: dt_rng).desc(:w_date).each do |d|
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s["#{ params[:date_start] },#{ params[:date_end] }"][k.tr('_', '.')][k2] += v2
          end
        end
      end

      fn = "exports/#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "汇总") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            title_data = EXPORT_QUERY_SUMMARY_CSV.values
            # 添加title
            sheet.add_row title_data, style: title
            # 上面是title部分，下面是数据部分
            styles = []
            types = []
            num_style = workbook.styles.add_style({ format_code: '0.00' })
            EXPORT_QUERY_SUMMARY_CSV.keys.each do |k|
              styles << (k =~ /_fee$/i ? num_style : nil)
              types << (k =~ /_fee$/i ? :float : :string)
            end
            s.each do |k, v|
              data = [
                k,
                v['total']['order_count'],
                v['total']['total_fee'].to_yuan,
                v['total']['total_trade_fee'].to_yuan,
                v['total']['total_settle_fee'].to_yuan,
                v['total']['total_refund_fee'].to_yuan,
                v['total']['amount_settle_fee'].to_yuan,
              ]
              sheet.add_row data, types: types, style: styles
              v.each do |k2, v2|
                if k2.to_s != 'total'
                  data = [
                    TradeOrder::FRONT_PAY_TYPE_DESC[k2],
                    v2['order_count'],
                    v2['total_fee'].to_yuan,
                    v2['total_trade_fee'].to_yuan,
                    v2['total_settle_fee'].to_yuan,
                    v2['total_refund_fee'].to_yuan,
                    v2['amount_settle_fee'].to_yuan,
                  ]
                  sheet.add_row data, types: types, style: styles
                end
              end
            end
          end
          p.serialize(fn_d)
        end

        dt = DownloadToken.create! file_name: fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    get '/today' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      s = Hash.default_hash_0
      # CurrentSummary.where(:merchant_id.in =>  @mids, w_date: Date.current).each do |d|
      CurrentSummary.where(:level_code.in =>  @lcs, w_date: Date.current).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|

            # next if k2[@deny_prefix]
            # if k2[@allow_prefix]
            #   k2 = +k2.to_s
            #   k2[@allow_prefix] = ''
            # end

            s[k.tr('_', '.')][k2] += v2
          end
        end
      end

      # PooulDailyBillSummary.where(:merchant_id.in =>  @mids, w_date: Date.current, sub_mch_id: 'cmbc_fund').each do |d|
      PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: Date.current, sub_mch_id: 'cmbc_fund').each do |d|
        d.summary.each { |k, v| v.each { |k2, v2| s[k.tr('_', '.')][k2] += v2 }}
      end

      halt_ok data: s
    end

    #?merchant_id=**&desc=1&time_start=***&time_end=***
    post '/search_order' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      # ta = params[:time_start] && Time.at(params[:time_start].to_i) || Date.current.to_time
      # tb = params[:time_end] && Time.at(params[:time_end].to_i) || Time.current
      # t_rng = params_time_range

      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      qdoc  = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      qable = PayOrder.includes(:merchant).where(qdoc)

      halt_ok data: page(qable)#.map {|d| d.as_json.platform_tenant_filter(delete_prefix: @deny_prefix, blank_prefix: @allow_prefix) }
    end

    EXPORT_ORDER_CSV = {
      created_at:           '创建时间',
      updated_at:           '更新时间',
      _type:                '渠道',
      merchant_id:          '商户编号',
      partner_mch_id:       '自定义编号',
      business_short_name:  '商户简称',
      parent_merchant_name: '父级商户简称',
      _id:                  '平台订单号',
      mch_trade_id:         '商户订单号',
      pay_type:             '支付类型',
      trade_state:          '支付状态',
      total_fee:            '支付金额',
      settle_rate:          '手续费率',
      trade_fee:            '手续费金额',
      settle_fee:           '结算金额',
      refund_fee:           '退款金额',
      op_user_id:           '操作员编号',
      body:                 '商品描述'
    }
    post '/export_order' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      m = Merchant.find(params[:merchant_id])

      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      qdoc  = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      qable = PayOrder.includes(:merchant).where(qdoc).desc(:id)

      if qable.count > 40000
        halt_err :count_out_range
      else
        random = nonce_str
        csv_fn = "export_orders/export_order_#{ random }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        headers = EXPORT_ORDER_CSV.values
        # 20200102 add 配置中需要导出的字段
        extends = MerchantConfig.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id)).first.try(:extends).to_a
        headers = headers + extends.map{ |e| e[:cn_name] } if extends.count > 0
        # 20200616 add 需要导出的自定义字段
        po_items = Item::PayOrder.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id), need_export: true).desc(:sort).all
        headers = headers + po_items.map(&:cn_name) if po_items.count > 0
        # 20201019 add 添加导出title前要将商户字眼全部换掉
        if m.platform_merchant? || m.tenant_merchant?
          pm = m.platform_merchant? ? m : m.platform_merchant
          it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
          headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
        end
        CSV.create_with_bom(fn_d, headers: headers) do |csv|
          qable.each do |o|
            d = o.as_json#.platform_tenant_filter(delete_prefix: @deny_prefix, blank_prefix: @allow_prefix)
            data = EXPORT_ORDER_CSV.keys.map do |k|
              if k.in?([:partner_mch_id, :business_short_name])
                v = d['merchant_info'][k]
              elsif k == :parent_merchant_name
                v = Merchant.find(o.merchant.parent_id).business[:short_name]
              else
                v = _cent_to_yuan(k, d.try('[]', k.to_s))
              end
              v = "`#{v}" if k.in?([:merchant_id, :partner_mch_id, :mch_trade_id])
              v = PayOrder::PAY_TYPE_DESC[v] if k == :pay_type
              v = Response::TRADE_DESC[v.to_i] if k == :trade_state
              v = PayOrder::TYPE_DESC[v] if k == :_type

              v
            end
            # 20200102 add 配置中需要导出的字段
            if extends.count > 0
              extends.map{ |e| e[:en_name] }.each do |en_name|
                j = o.dig(:extend_data, en_name.to_sym)
                data << (/^[0-9]*$/.match(j).to_s.length > 0 ? ('`' + j) : j)
              end
            end
            # 20200616 add 需要导出的自定义字段
            po_items.map(&:en_name).each { |en_name| data << o.try(en_name.to_sym) } if po_items.count > 0
            csv << data
          end
        end
        dt = DownloadToken.create! file_name: csv_fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

    post '/search_cmbc_fund' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      # ta = params[:time_start] && Time.at(params[:time_start].to_i) || Date.current.to_time
      # tb = params[:time_end] && Time.at(params[:time_end].to_i) || Time.current
      # t_rng = ta..tb

      # qdoc  = (@t || {}).merge :merchant_id.in =>  @mids, tran_at: params_time_range
      qdoc  = (@t || {}).merge :level_code.in => @lcs, tran_at: params_time_range
      qable =  CmbcFund.includes(:merchant).where(qdoc)
      halt_ok data: page(qable)
    end

    EXPORT_CMBC_FUND_CSV = {
      tran_at:              '交易时间',
      tran_amount_fee:      '交易金额',
      id:                   '平台单号',
      reqSeq:               '银行流水号',
      merchant_id:          '商户编号',
      partner_mch_id:       '自定义商户编号',
      short_name:           '商户简称',
      parent_merchant_name: '父级商户简称',
      draweeAccType:        '付款账户类型',
      draweePartyId:        '付款行编码',
      draweePartyName:      '付款银行名称',
      draweeAccNo:          '付款人账号',
      draweeAccName:        '付款人户名',
      payeeAccNo:           '收款账号',
      payeeAccName:         '收款户名',
      postscript:           '客户附言',
      summary:              '银行附言'
    }
    post '/export_cmbc_fund' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, tran_at: params_time_range
      qdoc  = (@t || {}).merge :level_code.in => @lcs, tran_at: params_time_range
      qable =  CmbcFund.includes(:merchant).where(qdoc).desc(:id)

      if qable.count > 5000
        halt_err :count_out_range
      else
        random = nonce_str
        csv_fn = "export_cmbc_funds/export_cmbc_funds_#{ random }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        headers = EXPORT_CMBC_FUND_CSV.values
        # 20201019 add 添加导出title前要将商户字眼全部换掉
        m = Merchant.find(params[:merchant_id])
        if m.platform_merchant? || m.tenant_merchant?
          pm = m.platform_merchant? ? m : m.platform_merchant
          it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
          headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
        end
        CSV.create_with_bom(fn_d, headers: headers) do |csv|
          qable.each do |d|
            m = Merchant.find(d.merchant_id)
            csv << EXPORT_CMBC_FUND_CSV.keys.map do |k|
              if k == :partner_mch_id
                v = "`#{ m.try(:partner_mch_id) }"
              elsif k == :short_name
                v = "#{ m.business[:short_name] }"
              elsif k == :parent_merchant_name
                v = "#{ m.parent.business[:short_name] }"
              elsif k.in?([:merchant_id, :reqSeq, :draweePartyId, :draweeAccNo, :payeeAccNo])
                v = "`#{ d.try(k) }"
              else
                v = _cent_to_yuan(k, d.try(k))
              end

              v
            end
          end
        end
        dt = DownloadToken.create! file_name: csv_fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

    #id=***
    get '/cmbc_fund_detail' do
      cf = CmbcFund.find(params[:id])
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(cf[:merchant_id])
      halt_ok data: cf.merge(platform_merchant_info: cf.platform_merchant_info)
    end

    #trade_id=***
    get '/trade_detail' do
      #鉴权。
      o = PayOrder.find(params[:trade_id])
      privs_required! o[:merchant_id], 'Bill/r'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(o[:merchant_id])

      h = o.as_json#.platform_tenant_filter(delete_prefix: @deny_prefix, blank_prefix: @allow_prefix)
      doc = {
        pay_order: h,
        pay_route: o.pay_route&.slice(:_type, :channel_mch_id, :_id, :split_rate),
        refunds: o.refund_orders.only(:_id, :refund_fee, :refund_status, :refund_desc, :created_at, :success_at, :mch_refund_id, :refund_trade_fee, :op_user_id),
        royalty_params: RoyaltyParam.where(biz_id: o.id),
        plastic_order: PlasticOrder.where(pay_order_id: o.id).first,
        platform_merchant_info: o.merchant.platform_merchant&.basic_info,
        # response: o.responses,
        # merchant: o.merchant.merchant_info
      }
      halt_ok data: doc
    end

    get '/bill_detail' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      if params[:type] == 'pay_order'
        d = PooulDailyBillDetail.where(merchant_id: params[:merchant_id], pay_order_id: params[:trade_id], refund_order_id: nil).exists?
      else
        d = PooulDailyBillDetail.where(merchant_id: params[:merchant_id], refund_order_id: params[:trade_id]).exists?
      end

      halt_ok data: d
    end

  end
end
