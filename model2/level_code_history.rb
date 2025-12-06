# frozen_string_literal: true

module Ns
  class LevelCodeHistory
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :merchant_id, type: String
    field :level_code, type: String
    field :start_at, type: Time
    field :end_at, type: Time

    belongs_to :merchant

  end
end