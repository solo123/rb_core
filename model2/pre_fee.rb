# frozen_string_literal: true

module Ns
  class PreFee
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:PreFee) }
    field :fee, type: Integer # 金额，单位分
    field :name, type: String # 名称
    field :desc, type: String # 描述

    belongs_to :platform_merchant

  end
end

