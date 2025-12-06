# frozen_string_literal: true

module Ns
  class IpLimit
    include Mongoid::MyDbTools
    # include Mongoid::Timestamps

    # field :_id, type: Integer, default: ->{ AutoIncId.get_next(:IpLimit) }
    field :ip, type: String
    field :minute_at, type: String
    field :count, type: Integer, default: 0
    # field :expired_at, type: Time#, default: ->{ 1.minute.after }

    index({ ip: 1, minute_at: 1 })
    # expire_after 0, field_name: 'expired_at'
    index({ expire_at: 1 }, expire_after_seconds: 0) # auto expirecy

  end
end
