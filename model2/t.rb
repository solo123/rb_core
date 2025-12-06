# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class T
    include Mongoid::MyDbTools
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:T) }

    field :a, type: Hash
    embeds_one :sub
  end

  class Sub
    include Mongoid::MyDbTools
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:T) }

    field :kk, type: String, default: 'aaaa'
    field :ff, type: Integer

    as_json_filter without: %i[_id]
    embedded_in :t
  end
end
