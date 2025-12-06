# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class ZtfzdfBind
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }

    belongs_to :merchant

    # index merchant_id: 1, priority: -1

  end
end
