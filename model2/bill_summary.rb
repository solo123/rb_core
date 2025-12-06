# frozen_string_literal: true

module Ns
  class BillSummary
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:BillSummary) }

    # has_many :pooul_daily_bill_details
    # belongs_to :merchant, index: true, inverse_of: nil

    # index({merchant_id: 1, w_date: -1, sub_mch_id: 1}, unique: true)
    # index({level_code: 1, w_date: -1})
    # index w_date: -1

    field :total_fee, type: Integer, default: 0
    field :order_count, type: Integer, default: 0
    field :total_trade_fee, type: Integer, default: 0
    field :total_settle_fee, type: Integer, default: 0
    field :total_refund_fee, type: Integer, default: 0
    field :amount_settle_fee, type: Integer, default: 0

    belongs_to :merchant

    index({ merchant_id: 1, w_date: 1, search_type: 1, value: 1 })
    index w_date: 1

    before_create do |s|
      s[:level_code] = s.merchant&.level_code
    end

    class Pay < self
    end

  end
end
