# frozen_string_literal: true

module Ns
  class MerchantSummary
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:MerchantSummary) }

    field :total_count, type: Integer, default: 0
    field :business_count, type: Integer, default: 0
    field :dealer_count, type: Integer, default: 0

    belongs_to :merchant

    index({ merchant_id: 1, w_date: 1 })
    index w_date: 1

    before_create do |s|
      s[:level_code] = s.merchant&.level_code
    end

  end
end
