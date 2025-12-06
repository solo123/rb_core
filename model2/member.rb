# frozen_string_literal: true

module Ns
  class Member
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: String, default: ->{ rand(10**11...10**12).to_s }
    field :belong_merchant_id , type: String
    field :from_merchant_id, type: String
    field :source, type: Integer # 1.系统创建, 2.自主注册, 3.商户接口创建
    field :user_id, type: Integer
    field :member_level_id, type: Integer
    field :start_at, type: Time
    field :end_at, type: Time
    field :cmbc_eacno, type: String

  end
end
