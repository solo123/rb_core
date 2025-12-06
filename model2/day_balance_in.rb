# frozen_string_literal: true

module Ns
  class DayBalanceIn
    include Mongoid::MyDbTools
    # include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:DayBalanceIn) }

    field :merchant_id, type: String
    field :w_date, type: Date

    field :balance_in, type: Integer, default: 0
    field :expired_at, type: Time, default: ->{ 30.days.after }

    index({merchant_id: 1, w_date: 1})
    # index({merchant_id: 1, level_code: 1, w_date: 1}, unique: true)
    expire_after 0, field_name: 'expired_at'

    belongs_to :merchant

    def self.in_log(po, ro = nil)
      d = find_or_create_by(merchant_id: po[:merchant_id], w_date: Date.current)

      if ro.present?
        if ro.refund_status == 1
          # 退款出金
          ro_settle_fee = ro.refund_fee - ro[:refund_trade_fee].to_i
          d.inc(balance_in: -1 * (ro_settle_fee))
          rl = ro[:refund_list]
          if rl.present?
            rl.each do |r|
              next unless r[:refund_fee].to_i > 0
              next if r[:merchant_id] == ro[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
              rd = find_or_create_by(merchant_id: r[:merchant_id], w_date: Date.current)
              d.inc(balance_in: r[:refund_fee])
              rd.inc(balance_in: -1 * r[:refund_fee])
            end
          end
        elsif ro.refund_status == 3
          # 退款失败返还
          ro_settle_fee = ro.refund_fee - ro[:refund_trade_fee].to_i
          d.inc(balance_in: ro_settle_fee)
          rl = ro[:refund_list]
          if rl.present?
            rl.each do |r|
              next unless r[:refund_fee].to_i > 0
              next if r[:merchant_id] == ro[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
              rd = find_or_create_by(merchant_id: r[:merchant_id], w_date: Date.current)
              d.inc(balance_in: -1 * r[:refund_fee])
              rd.inc(balance_in: r[:refund_fee])
            end
          end
        end
      else
        if po.trade_state == 0
          # 支付入金
          d.inc(balance_in: po.settle_fee)
          royalties = RoyaltyParam.where(biz_id: po.id).all
          if royalties.present?
            royalties.each do |r|
              next unless r[:royalty_fee].to_i > 0
              next if r[:trans_in] == po[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
              rd = find_or_create_by(merchant_id: r[:trans_in], w_date: Date.current)
              d.inc(balance_in: -1 * r[:royalty_fee])
              rd.inc(balance_in: r[:royalty_fee])
            end
          end
        elsif po.trade_state == 5
          # 撤销出金
          d.inc(balance_in: -1 * po.settle_fee)
          royalties = RoyaltyParam.where(biz_id: po.id).all
          if royalties.present?
            royalties.each do |r|
              next unless r[:royalty_fee].to_i > 0
              next if r[:trans_in] == po[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
              rd = find_or_create_by(merchant_id: r[:trans_in], w_date: Date.current)
              d.inc(balance_in: r[:royalty_fee])
              rd.inc(balance_in: -1 * r[:royalty_fee])
            end
          end
        end
      end
    end

  end
end
