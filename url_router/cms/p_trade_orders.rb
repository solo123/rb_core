#frozen_string_literal: true

module Ns
  class Url_Cms_PTradeOrders < AppBase

    before do
      # login_required!
      pooul_user_only!
    end

    post '/p_search' do
      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge created_at: params_time_range
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info
      qable = qable.in(merchant_id: mids) if mids

      halt_ok data: page(qable).map{ |o| o.as_json.merge({ pay_order_id: o[:pay_order_id] }.compact_blank) }
    end

    post '/p_search/count' do
      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge created_at: params_time_range
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info
      qable = qable.in(merchant_id: mids) if mids

      halt_ok data: qable.count
    end

    EXPORT_TRADE_ORDER_CSV = {
      created_at:                    '创建时间',
      updated_at:                    '更新时间',
      merchant_id:                   '商户编号',
      partner_mch_id:                '自定义编号',
      business_short_name:           '商户简称',
      corporate_full_name:           '商户全称',
      platform_merchant_id:          '平台商户编号',
      platform_partner_mch_id:       '平台自定义编号',
      platform_business_short_name:  '平台商户简称',
      platform_corporate_full_name:  '平台商户全称',
      parent_merchant_id:            '父级商户编号',
      parent_partner_mch_id:         '父级自定义编号',
      parent_business_short_name:    '父级商户简称',
      parent_corporate_full_name:    '父级商户全称',
      _type:                         '类型',
      pay_type:                      '支付类型',
      channel_type:                  '支付渠道',
      pay_order_id:                  '平台支付单号',
      biz_id:                        '平台业务单号',
      mch_biz_id:                    '商户业务单号',
      out_biz_id:                    '渠道业务单号',
      total_fee:                     '总金额',
      settle_rate:                   '手续费率',
      trade_fee:                     '手续费金额',
      settle_fee:                    '应结算金额',
      refund_fee:                    '退款金额',
      op_user_id:                    '操作员编号',
      trade_status:                  '状态',
      user_info:                     '交易对手',
      remarks:                       '备注',
    }
    post '/p_export' do
      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge created_at: params_time_range
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info
      qable = qable.in(merchant_id: mids) if mids

      if qable.count > 10000
        halt_err :count_out_range
      else
        fn = "exports/#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "交易明细") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            title_data = EXPORT_TRADE_ORDER_CSV.values
            # 添加title
            sheet.add_row title_data, style: title
            # 上面是title部分，下面是数据部分
            styles = []
            types = []
            num_style = workbook.styles.add_style({ format_code: '0.00' })
            EXPORT_TRADE_ORDER_CSV.keys.each do |k|
              styles << (k =~ /_fee$/i ? num_style : nil)
              types << (k =~ /_fee$/i ? :float : :string)
            end
            qable.each do |o|
              d = o.as_json#.platform_tenant_filter(delete_prefix: @deny_prefix, blank_prefix: @allow_prefix)
              data = EXPORT_TRADE_ORDER_CSV.keys.map do |k|
                if k.in?([:created_at, :updated_at])
                  v = d.try('[]', k.to_s).strftime('%F %T')
                else
                  v = _cent_to_yuan(k, d.try('[]', k.to_s))
                  v = TradeOrder::STATUS_DESC[v.to_i] if k == :trade_status
                  v = TradeOrder::TYPES_DESC[v] if k == :_type
                  v = TradeOrder::PAY_TYPE_DESC[v] if k == :pay_type
                  v = TradeOrder::CHANNEL_TYPE_DESC[v] if k == :channel_type
                  v = o.try(:pay_order_id) if k == :pay_order_id
                  v = 0 if o.class == Ns::TradeOrder::Income::CmbcFund && k == :trade_fee
                  v = o.total_fee.to_yuan if o.class == Ns::TradeOrder::Income::CmbcFund && k == :settle_fee
                end
                v
              end
              # 添加数据
              sheet.add_row data, types: types, style: styles
            end
          end
          p.serialize(fn_d)
        end

        dt = DownloadToken.create! file_name: fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

    post '/p_search_order' do
      if @t && @t[:pay_types]
        pay_types = @t.delete(:pay_types)
      end
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge created_at: params_time_range
      qable = PayOrder.where(qdoc)
      qable = qable.in(pay_type: pay_types) if pay_types
      qable = qable.in(merchant_id: mids) if mids

      halt_ok data: page(qable)
    end

    post '/p_search_order/count' do
      if @t && @t[:pay_types]
        pay_types = @t.delete(:pay_types)
      end
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge created_at: params_time_range
      qable = PayOrder.where(qdoc)
      qable = qable.in(pay_type: pay_types) if pay_types
      qable = qable.in(merchant_id: mids) if mids

      halt_ok data: qable.count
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
    post '/p_export_order' do
      if @t && @t[:pay_types]
        pay_types = @t.delete(:pay_types)
      end
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge created_at: params_time_range
      qable = PayOrder.where(qdoc)
      qable = qable.in(pay_type: pay_types) if pay_types
      qable = qable.in(merchant_id: mids) if mids

      if qable.count > 10000
        halt_err :count_out_range
      else
        csv_fn = "export_orders/export_order_#{ nonce_str }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        headers = EXPORT_ORDER_CSV.values
        CSV.create_with_bom(fn_d, headers: headers) do |csv|
          qable.each do |o|
            d = o.as_json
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
            csv << data
          end
        end
        dt = DownloadToken.create! file_name: csv_fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

    post '/p_search_cmbc_fund' do
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge tran_at: params_time_range
      qable = CmbcFund.includes(:merchant).where(qdoc)
      qable = qable.in(merchant_id: mids) if mids

      halt_ok data: page(qable)
    end

    post '/p_search_cmbc_fund/count' do
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge tran_at: params_time_range
      qable = CmbcFund.includes(:merchant).where(qdoc)
      qable = qable.in(merchant_id: mids) if mids

      halt_ok data: qable.count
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
    post '/p_export_cmbc_fund' do
      if @t && @t[:parent_id]
        mids = Merchant.where(parent_id: @t.delete(:parent_id)).pluck(:id)
      end
      if @t && @t[:merchant_id]
        m = Merchant.find(@t.delete(:merchant_id))
        mids = m.descendant_ids << m.id
      end
      qdoc = (@t || {}).merge tran_at: params_time_range
      qable = CmbcFund.includes(:merchant).where(qdoc)
      qable = qable.in(merchant_id: mids) if mids

      if qable.count > 10000
        halt_err :count_out_range
      else
        csv_fn = "export_cmbc_funds/export_cmbc_funds_#{ nonce_str }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        headers = EXPORT_CMBC_FUND_CSV.values
        CSV.create_with_bom(fn_d, headers: headers) do |csv|
          qable.each do |d|
            m = d.merchant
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

  end
end
