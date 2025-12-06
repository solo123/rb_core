# frozen_string_literal: true

module Ns
  class DataType
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:DataType) }
    field :name, type: String

    belongs_to :platform_merchant, index: true

    auto_sub_class

  end
end
