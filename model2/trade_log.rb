# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class TradeLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:TradeLog) }
    belongs_to :pay_order, inverse_of: nil

    index pay_order_id: 1, id: 1
    as_json_filter without: %i[created_at pay_order_id], methods: %i[logged_at]

    def self.log(pay_order_id, act, body)
      create pay_order_id: pay_order_id, act: act, body: body
    end

    def logged_at
      created_at.to_s
    end

  end
end
