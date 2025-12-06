#frozen_string_literal: true

module Ns
  class RefundFill
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :fill_fee, type: Integer

    belongs_to :merchant
    belongs_to :pay_order
    belongs_to :refund_order

  end
end
