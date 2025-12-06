# frozen_string_literal: true

module Ns
  class WxConfig
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:WxConfig) }
    field :name, type: String # 名称
    field :appid, type: String # appid
    field :secret, type: String # secret

  end
end

