# frozen_string_literal: true

module Ns
  class OrderType

    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:OrderType) }

    field :name, type: String # 名称

    belongs_to :platform_merchant, index: true

  end
end
