# frozen_string_literal: true

module Ns
  class CreditOrderLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next('CreditOrderLog') }

    field :merchant_short_name, type: String
    field :total_fee, type: Integer
    # field :status, type: Integer
    # field :cancel_desc, type: String

    belongs_to :merchant, index: true
    belongs_to :user, index: true, inverse_of: nil  # auditor
    belongs_to :credit_order, index: true

    # as_json_filter methods: %i[co_info]

    # def co_info
    #   credit_order
    # end

    def self.log co, uid, status = 3
      co.slice(:merchant_id, :merchant_short_name).merge({
        credit_order_id: co.id,
        total_fee: co.total_fee,
        reduct_fee: co.reduct_fee,
        status: co.status,
        user_id: uid
      })
    end
    
  end
end
