# frozen_string_literal: true

module Ns
  class SingleOrder

    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    include OrderNotifyable

    field :mch_single_id, type: String # 商户自定义单号
    field :order_at, type: Date # 订单日期
    field :total_fee, type: Integer # 分，账单金额
    field :pay_status, type: Boolean, default: false
    # field :notify_url, type: String # 通知地址

    belongs_to :merchant, index: true

    before_create do |s|
      s[:merchant_short_name] = merchant.business[:short_name]
      s[:parent_merchant_id] = merchant.parent_id
      s[:parent_merchant_short_name] = merchant.parent.business[:short_name]
      s[:platform_merchant_id] = merchant.platform_merchant_id
    end

    after_update do |s|
      if pay_status_changed?
        s.single_order_notified
      end
    end

  end
end
