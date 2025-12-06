# frozen_string_literal: true

module Ns
  class IdentifyLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :real_name, type: String
    field :idcard_num, type: String
    field :user_id, type: Integer
    field :merchant_id, type: String
    field :business_short_name, type: String
    field :partner_mch_id, type: String
    field :platform_merchant_id, type: String
    field :amount, type: Integer
    field :out_identify_id, type: String
    field :status, type: Boolean, default: false
    field :remark, type: String

    class Wechat < self
    end

    class Alipay < self
    end

  end
end
