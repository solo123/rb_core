# frozen_string_literal: true

module Ns
  class ReceiveOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :biz_id, type: String
    field :platform_merchant_id, type: String
    field :up_merchant_id, type: String
    field :sub_merchant_id, type: String
    field :receive_fee, type: Integer
    field :receive_type_id, type: Integer
    field :receive_type_name, type: String
    field :note, type: String
    field :op_user_id, type: Integer

    belongs_to :up_merchant, :class_name => 'Ns::Merchant'
    belongs_to :sub_merchant, :class_name => 'Ns::Merchant'

    index biz_id: 1
    # index({ biz_id: 1, _type: 1 })
    index up_merchant_id: 1
    index sub_merchant_id: 1

    before_create do |s|
      s[:up_merchant_short_name] = up_merchant.dig(:business, :short_name)
      s[:sub_merchant_short_name] = sub_merchant.dig(:business, :short_name)
    end

    after_create do |s|
      if s._type == 'Ns::ReceiveOrder::TradeOrder'
        biz = Ns::TradeOrder.find(s[:biz_id])
      else
        biz = Ns::EcpRedund.find_by(transSeqNo: s[:biz_id])
      end
      biz.inc(received_fee: receive_fee)
      # 如果平台有配置通知地址，则发送认领记录通知
      mc = MerchantConfig.where(merchant_id: platform_merchant_id).first
      if mc[:receive_notify_url].present?
        data = self.as_json
        doc = {
          url:              mc[:receive_notify_url],
          jwt_str:          data.to_pooul_jwt,
          receive_order_id: self.id,
          jwt_content:      data,
        }
        NotifyJob.Constget(:ReceiveOrder).push!(doc)
      end
    end

    class TradeOrder < self
    end

    class EcpRedund < self
    end

  end
end
