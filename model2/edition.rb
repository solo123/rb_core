# frozen_string_literal: true

module Ns
  class Edition
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:Edition) }
    field :title, type: String
    field :edit_date, type: Date
    field :detail, type: String

  end
end

