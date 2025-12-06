# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class DownloadToken
    include Mongoid::MyDbTools
    #include Mongoid::Timestamps

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:DownloadToken) }
    field :file_name, type: String

  end
end
