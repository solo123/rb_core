# frozen_string_literal: true

module Ns
  class EcpRedund
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:EcpRedund) }
    field :transSeqNo, type: String
    field :transDate, type: Date
    # 已认领金额
    field :received_fee, type: Integer, default: 0

    index_unique :transSeqNo

    as_json_filter methods: %i[unreceived_fee]

    def unreceived_fee
      self[:amount].to_s.to_cent - self[:received_fee].to_i
    end

  end
end
