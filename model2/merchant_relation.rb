# frozen_string_literal: true

module Ns
  class MerchantRelation
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:MerchantRelation) }
    field :relation_type_id, type: Integer
    field :relation_type_name, type: String
    field :note, type: String # 关联说明
    field :op_user_id, type: Integer # 操作员id
    field :up_merchant_id, type: String # 上级商户id
    field :sub_merchant_id, type: String # 下级商户id

    belongs_to :up_merchant, :class_name => 'Ns::Merchant', index: true
    belongs_to :sub_merchant, :class_name => 'Ns::Merchant'
    belongs_to :platform_merchant, index: true

    # index({ up_merchant_id: 1 })
    index({ sub_merchant_id: 1 })
    index({ up_merchant_id: 1, sub_merchant_id: 1 }, unique: true)

    before_create do |s|
      s[:up_merchant_short_name] = up_merchant.dig(:business, :short_name)
      s[:sub_merchant_short_name] = sub_merchant.dig(:business, :short_name)
    end

  end
end

