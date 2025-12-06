# frozen_string_literal: true

module Ns
  class OperAuth
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    # field :platform_merchant_id, type: String
    field :applicant_id, type: Integer # 申请人id
    field :recipient_id, type: Integer # 接收人id
    field :status, type: Integer, default: -1 # 该条授权的状态，-1: 初始化, 0: 通过, 1: 拒绝

    belongs_to :merchant, index: true
    belongs_to :recipient, class_name: 'Ns::User', foreign_key: :recipient_id
    belongs_to :applicant, class_name: 'Ns::User', foreign_key: :applicant_id

    class Refund < self

      # field :pay_order_info
      # field :refund_order_info
      belongs_to :pay_order
      belongs_to :refund_order

    end

  end
end
