#frozen_string_literal: true

module Ns
  class OperLog
    include Mongoid::MyDbTools
    # include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:OperLog) }

    field :platform_merchant_id, type: String
    field :merchant_id, type: String
    field :user_id, type: Integer
    field :mobile, type: String
    field :oper_at, type: Time
    field :oper_type, type: Integer # 1 从v1到v2 2 从v2到v1
    field :memo, type: String # 说明

  end
end
