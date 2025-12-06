# frozen_string_literal: true

module Ns
  class AuthUser
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:AuthUser) }

    field :merchant_id, type: String
    field :merchant_short_name, type: String
    field :platform_merchant_id, type: String
    field :platform_merchant_short_name, type: String
    field :real_name, type: String
    field :idcard_num, type: String
    field :mobile, type: String
    field :images, type: Array
    field :status, type: Boolean, default: false
    field :user_ids, type: Array
    # field :audit_status, type: Integer # nil: 审核通过 1: 审核中 2 审核拒绝
    # field :audit_desc, type: String # 审核原因

    belongs_to :merchant

    before_create do |s|
      s[:merchant_short_name] = merchant.dig(:business, :short_name)
      s[:platform_merchant_id] = merchant.platform_merchant_id
      s[:platform_merchant_short_name] = merchant.platform_merchant.dig(:business, :short_name)
    end

  end
end
