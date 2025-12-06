# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class CurrentSummary
    include Mongoid::MyDbTools
    #include Mongoid::Timestamps

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:CurrentSummary) }
    # field :w_date, type: Date
    field :merchant_id, type: String
    field :w_date, type: Date

    field :summary, type: Hash, default: {}
    field :expired_at, type: Time, default: ->{ Date.tomorrow.to_time }

    index({merchant_id: 1, w_date: 1})
    index({merchant_id: 1, level_code: 1, w_date: 1}, unique: true)
    expire_after 0, field_name: 'expired_at'

    belongs_to :merchant

    TPL = {
      total_fee: 0,
      order_count: 0,
      total_refund_fee: 0,

      total_trade_fee: 0,
      total_settle_fee: 0,
      amount_settle_fee: 0
    }

    def self.sum(po, refund_fee = nil)
      #如果不设置结算费率，抛锚
      d = find_or_create_by(merchant_id: po[:merchant_id], level_code: po.merchant.level_code, w_date: Date.current)
      s = d.summary

      pay_type = po.pay_type.tr('.', '_')
      s[pay_type] ||= TPL.dup
      s[:total] ||= TPL.dup

      p = s[pay_type]
      t = s[:total]

      p[:order_count] += 1
      t[:order_count] += 1

      if refund_fee
        rf = refund_fee #退款

        p[:total_refund_fee] += rf
        t[:total_refund_fee] += rf

        if po.inward? # 代收的，目前大都云没用，广州结算中心是冲正，全额退，取po中的trade_fee
          f3 = po[:trade_fee]
        else
          f3 = calc_trade_fee(rf, po.settle_rate) #手续费
        end
        p[:total_trade_fee] -= f3
        t[:total_trade_fee] -= f3

        f4 = rf - f3
        p[:amount_settle_fee] -= f4 #总计结算费用
        t[:amount_settle_fee] -= f4 #总计结算费用
      else
        p[:total_fee] += po[:total_fee]
        t[:total_fee] += po[:total_fee]

        #手续费
        p[:total_trade_fee] += po[:trade_fee]
        t[:total_trade_fee] += po[:trade_fee]

        #结算费用
        p[:total_settle_fee] += po[:settle_fee]
        t[:total_settle_fee] += po[:settle_fee]

        p[:amount_settle_fee] += po[:settle_fee] #总计结算费用
        t[:amount_settle_fee] += po[:settle_fee] #总计结算费用
      end

      d.set summary: s
    end
  end
end

__END__

 "wechat_scan": {
       "total_fee": NumberInt(99),
       "total_trade_fee": NumberInt(1),
       "total_settle_fee": NumberInt(98),
       "total_refund_fee": NumberInt(0),
       "order_count": NumberInt(1),
       "amount_settle_fee": NumberInt(98)
    },
