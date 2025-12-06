# frozen_string_literal: true

module Ns
  class RouteCost
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:RouteCost) }

    field :channel_type, type: String
    field :pay_type, type: String
    field :cost, type: Integer

  end
end

