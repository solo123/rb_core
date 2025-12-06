# frozen_string_literal: true

module Ns
  class SmsPack
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:SmsPack) }
    field :name, type: String # 套餐名
    field :sms_count, type: Integer # 短信数量
    field :pack_fee, type: Integer # 费用

  end
end
