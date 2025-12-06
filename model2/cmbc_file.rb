# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class CmbcFile
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:CmbcFile) }

    field :platform_merchant_id, type: String
    field :file_date, type: Date
    field :file_name, type: String

  end
end
