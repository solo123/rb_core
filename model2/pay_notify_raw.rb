#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayNotifyRaw
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:PayNotifyRaw) }
    field :post_body, type: String
    field :parsed_json, type: Hash,  default: -> { Json(post_body) rescue nil }
  end
end
