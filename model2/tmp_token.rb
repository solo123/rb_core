# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class TmpToken
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # as_json_filter without:, with:
    field :_id, type: String, default: ->{ SecureRandom.hex(20) } #login_token
    # alias_attribute :login_token, :_id
    belongs_to :user, index: true

    # TTL = 10.days
    # TTL = 15.minutes
    TTL = 1.day
    TouchWindow = 5.minutes
    expire_after TTL + TouchWindow, field_name: 'updated_at'

    def ttl_touch
      updated_at < TouchWindow.ago && self.touch
      self
    end
  end
end
