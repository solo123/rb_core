# frozen_string_literal: true

module Ns
  class IpBlack
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:IpBlack) }
    field :ip, type: String

  end
end
