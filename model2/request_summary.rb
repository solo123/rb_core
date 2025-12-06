# frozen_string_literal: true

module Ns
  class RequestSummary
    include Mongoid::MyDbTools

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:RequestSummary) }
    field :w_date, type: Date
    field :platform_merchant_id, type: String
    field :summary, type: Hash, default: {}

    index w_date: 1, platform_merchant_id: 1

  end
end
