# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class CmbcFund
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next(:CmbcFund) }
    field :tranDate, type: String
    field :tranTime, type: String
    field :tran_amount_fee, type: Integer #从tranAmount=中的元，转换为分

    field :tran_at, type: Time, default: ->{ Time.strptime tranDate + tranTime, '%Y%m%d%H%M%S%L' }

    field :notify_async, type: Boolean, default: false # 是否异步发送通知

    field :reqSeq, type: String
    validates_presence_of :reqSeq
    index_unique :reqSeq

    belongs_to :merchant, index: true, inverse_of: nil
    belongs_to :pay_order, index: true, inverse_of: nil
    belongs_to :credit_order, index: true, inverse_of: nil

    before_create do |s|
      s[:platform_merchant_id] = s.merchant.dig(:platform_merchant_id)
      s[:level_code] = s.merchant.level_code
      s[:partner_mch_id] = s.merchant.dig(:partner_mch_id)
    end
    # "tranAmount": "123.00"
    after_create do |s|
      begin
        add_to_pb_summary
      rescue
        Debug.log_ex($!, title: 'cmbc_fund_add_to_pb_summary_error')
        sleep(1)
        add_to_pb_summary
      end
      balance_log
      if pay_order # 如果pay_order存在，说明是转账支付
        actual_fee = tran_amount_fee + pay_order.actual_fee
        trade_state = actual_fee == pay_order.total_fee ? 0 : (actual_fee < pay_order.total_fee ? 7 : 8)
        user_info = (pay_order.try(:user_info).to_s.split(', ') << "#{ draweeAccName } #{ draweeAccNo }").join(', ')
        out_trade_id = (pay_order.try(:out_trade_id).to_s.split(', ') << reqSeq).join(', ')
        pay_order.update!(
          actual_fee: actual_fee,
          trade_state: trade_state,
          user_info: user_info,
          out_trade_id: out_trade_id
        )
      # elsif s.try(:is_credit_order) # 赊销单还款
      #   # 通知不发，但是记一笔trade_order
      #   TradeOrder.cmbc_fund_add(s)
      #   # 更新赊销单已还金额，创建流水
      #   update_co_and_generate_record
      else
        # 20181212 add 冗余trade_order
        TradeOrder.cmbc_fund_add(s)
        # 更新赊销单已还金额，创建流水
        update_co_and_generate_record
        # 发送通知
        forward_cmbc_notify
      end
      # 20190717 add 给上游发送通知
      Job::PaySucc.make_job(mod: 2, biz_id: id)
    end

    def merchant_info
      merchant.basic_info
    end

    def platform_merchant_info
      Merchant.find(platform_merchant_id).basic_info.rename_keys(TradeOrder::PlatformMerchantKeys)
    end

    def parent_merchant_info
      merchant.parent.basic_info.rename_keys(TradeOrder::ParentMerchantKeys)
    end

    def update_co_and_generate_record
      close_settle_credit = merchant&.platform_merchant&.merchant_config.try(:close_settle_credit)
      unless close_settle_credit
        s = self
        fee = s.tran_amount_fee
        # 只需要处理账单金额为正数的，负数账单不用管
        CreditOrder.where(merchant_id: merchant_id, status: -1, total_fee: { '$gt' => 0 }).asc(:expire_at).each do |co|
          if fee > co.surplus_fee # 如果大于剩余欠款
            fee = fee - co.surplus_fee
            co.settle_credit(co.surplus_fee)
          elsif fee == co.surplus_fee # 正好核销这笔
            co.settle_credit(co.surplus_fee)
            fee = 0
            break
          else # 当前这笔都不够
            co.settle_credit(fee)
            fee = 0
            break
          end
        end
        # 如果最后还有多出来的钱，就记到5
        # if fee > 0
        #   BalanceAccount.log(
        #     biz_id: s.id,
        #     biz_type: 13,
        #     amount: fee,
        #     trade_at: s.tran_at,
        #     merchant_id: s[:merchant_id],
        #     account_type: 5
        #   )
        # end
      end
    end

    def forward_cmbc_notify
      s = self
      # notify_url = merchant&.platform_merchant&.dig(:cmbc_config, :ecp_notify_url)
      notify_url = merchant&.platform_merchant&.merchant_config.try(:ecp_notify_url)
      notify_url = merchant&.platform_merchant&.dig(:cmbc_config, :ecp_notify_url) if notify_url.blank?
      # 不允许cmbc_config配了，再来zxzb_config配一次
      notify_url = merchant&.platform_merchant&.dig(:zxzb_config, :ecp_notify_url) if notify_url.blank?
      return if notify_url.blank?
      # 是否需要明文发送
      plaintext = merchant&.platform_merchant&.merchant_config.try(:plaintext)
      if s[:channel_type].to_s['snb']
        reqSeq23 = reqSeq
      else
        reqSeq23 = reqSeq[0...23]
      end
      doc = {
        url:          notify_url,
        plaintext:    plaintext,
        jwt_str:      s.as_document.merge({ reqSeq23: reqSeq23 }).to_pooul_jwt,
        jwt_content:  s.as_document.merge({ reqSeq23: reqSeq23 }),
        cmbc_fund_id: s.id,
        try_allowed:  10,
        try_at:       Time.current + 15.seconds,
      }
      if notify_async
        if job = NotifyJob.where('jwt_content.reqSeq23' => reqSeq23).first
          return if job.status == 'succ'
          job.update!(doc)
        else
          begin
            NotifyJob.Constget(:CmbcFund).push(doc)
          rescue
            Debug.log_ex($!, title: 'cmbc_fund_forward_cmbc_notify_error')
            sleep(1)
            forward_cmbc_notify
          end
        end
      else
        if job = NotifyJob.where('jwt_content.reqSeq23' => reqSeq23).first
          return if job.status == 'succ'
          job.update!(doc)
          job.mg_update '$set': {status: 'pending', updated_at: Time.current}, '$inc': {try_allowed: -1}
          job.start
        else
          begin
            NotifyJob.Constget(:CmbcFund).push!(doc)
          rescue
            Debug.log_ex($!, title: 'cmbc_fund_forward_cmbc_notify_error')
            sleep(1)
            forward_cmbc_notify
          end
        end
      end
    end

    def balance_log
      s = self
      if s[:channel_type].to_s['snb']
        BalanceAccount.log(
          biz_id: s.id,
          biz_type: 5,#业务名称，1. 交易支付，2. 支付手续费，3. 交易退款，4. 退费, 5.民生转账业务
          amount: s.tran_amount_fee,
          trade_at: s.tran_at,
          merchant_id: s[:merchant_id],
          account_type: 40
        )
      else
        BalanceAccount.log(
          biz_id: s.id,
          biz_type: 5,#业务名称，1. 交易支付，2. 支付手续费，3. 交易退款，4. 退费, 5.民生转账业务
          amount: s.tran_amount_fee,
          trade_at: s.tran_at,
          merchant_id: s[:merchant_id],
          account_type: 1
        )
      end
    end

    def tranAmount=(str)
      self[:tran_amount_fee] = str.to_cent
    end

    def transAmt=(str)
      self[:tran_amount_fee] = str.to_cent
    end

    as_json_filter methods: %i[merchant_info]

    def merchant_info
      merchant.basic_info
    end

    def add_to_pb_summary
      amt = tran_amount_fee
      pbs = PooulDailyBillSummary.find_or_create_by!(w_date: tran_at.strftime('%Y-%m-%d'), sub_mch_id: 'cmbc_fund', merchant_id: self[:merchant_id], platform_merchant_id: merchant.dig(:platform_merchant_id))
      # pbs = PooulDailyBillSummary.where(w_date: tran_at.strftime('%Y-%m-%d'), sub_mch_id: 'cmbc_fund', merchant_id: self[:merchant_id], platform_merchant_id: merchant.dig(:platform_merchant_id)).first
      # pbs = PooulDailyBillSummary.create!(w_date: tran_at.strftime('%Y-%m-%d'), sub_mch_id: 'cmbc_fund', merchant_id: self[:merchant_id], platform_merchant_id: merchant.dig(:platform_merchant_id)) if pbs.blank?
      pbs.mg_update(
        '$inc' => {
          'summary.cmbc_fund.total_fee':         amt,
          'summary.cmbc_fund.total_settle_fee':  amt,
          'summary.cmbc_fund.amount_settle_fee': amt,
          'summary.cmbc_fund.order_count':       1,
          'summary.total.total_fee':             amt,
          'summary.total.total_settle_fee':      amt,
          'summary.total.amount_settle_fee':     amt,
          'summary.total.order_count':           1
        },
        '$set' => {
          'summary.cmbc_fund.total_trade_fee':  0,
          'summary.cmbc_fund.total_refund_fee': 0,
          'summary.total.total_trade_fee':      0,
          'summary.total.total_refund_fee':     0
        }
      )
    end

    FUND_DETAIL_HEADERS = {
      tran_at:         '交易时间',
      tran_amount_fee: '交易金额',
      id:              '平台单号',
      pay_order_id:    '平台支付单号',
      reqSeq:          '银行流水号',
      merchant_id:     '商户编号',
      partner_mch_id:  '自定义商户编号',
      short_name:      '商户简称',
      draweeAccType:   '付款账户类型',
      draweePartyId:   '付款行编码',
      draweePartyName: '付款银行名称',
      draweeAccNo:     '付款人账号',
      draweeAccName:   '付款人户名',
      payeeAccNo:      '收款账号',
      payeeAccName:    '收款户名',
      postscript:      '客户附言',
      summary:         '银行附言',
    }
    DETAILS_FN = '/js/websites/data/tmp_csv/%s-%s-cmbc-fund-detail.csv'
    def self.make_fund_detail_csv(w_date = Date.yesterday)
      file_names = Hash.default_arr
      t_rng = w_date.all_day

      where(tran_at: t_rng).distinct(:merchant_id).compact.each do |mid|
        m = Merchant.find(mid)
        fn_d = DETAILS_FN % [mid, w_date.to_ymd_str]
        CSV.create_with_bom(fn_d, headers: FUND_DETAIL_HEADERS.values) do |csv|
          where(tran_at: t_rng, merchant_id: mid).asc(:id).each do |d|
            csv << FUND_DETAIL_HEADERS.keys.map do |k|
              if k == :partner_mch_id
                "`#{ m.try(:partner_mch_id) }"
              elsif k == :short_name
                "#{ m.business[:short_name] }"
              elsif k.in?([:merchant_id, :reqSeq, :draweePartyId, :draweeAccNo, :payeeAccNo])
                "`#{ d.try(k) }"
              else
                _cent_to_yuan(k, d.try(k))
              end
            end
          end
        end
        file_names[mid] << fn_d
      end
      file_names
    end

    def self.make_platform_fund_detail_csv(w_date = Date.yesterday)
      file_names = Hash.default_arr
      t_rng = w_date.all_day

      where(tran_at: t_rng).distinct(:platform_merchant_id).compact.each do |mid|
        fn_d = DETAILS_FN % [mid, w_date.to_ymd_str]
        file_names[mid] << fn_d
        CSV.create_with_bom(fn_d, headers: FUND_DETAIL_HEADERS.values) do |csv|
          where(tran_at: t_rng, platform_merchant_id: mid).asc(:id).each do |d|
            m = Merchant.find(d.merchant_id)
            csv << FUND_DETAIL_HEADERS.keys.map do |k|
              if k == :partner_mch_id
                "`#{ m.try(:partner_mch_id) }"
              elsif k == :short_name
                "#{ m.business[:short_name] }"
              elsif k.in?([:merchant_id, :reqSeq, :draweePartyId, :draweeAccNo, :payeeAccNo])
                "`#{ d.try(k) }"
              else
                _cent_to_yuan(k, d.try(k))
              end
            end
          end
        end
      end
      file_names
    end

  end
end

__END__
cmbc_fund: {

      "total_fee": NumberInt(325),
       "total_trade_fee": NumberInt(2),
       "total_settle_fee": NumberInt(323),
       "total_refund_fee": NumberInt(0),
       "order_count": NumberInt(1),
       "amount_settle_fee": NumberInt(323)
}
