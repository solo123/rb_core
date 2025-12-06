# frozen_string_literal: true

module Ns
  class TransReceipt
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :seq, type: String
    field :tran_date, type: Date
    field :acc, type: String
    field :file_name, type: String
    field :dt_id, type: String

    belongs_to :internal_transfer


  end
end
