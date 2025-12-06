#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

# {
#   "orderDate": "20170412",
#   "orderNo": "58ee1230ffea0e7baf1a09ac",
#   "origRespCode": "XE",
#   "origRespDesc": "系统处理中",
#   "payId": "20170412060006138652",
#   "payTime": "20170412194432",
#   "refundAmt": "0",
#   "requestNo": "58ee1711ffea0e7c364ec8dc",
#   "respCode": "00",
#   "respDesc": "交易成功",
#   "transAmt": "100",
#   "transId": "04",
#   "version": "V1.0"
# },

module Ns
  class PayQuery
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # field :_id, type: Integer, default: -> { AutoIncId.get_next(:PayQuery) }

    field :orig_doc, type: Hash, default: {}

    belongs_to :pay_order

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    def translate(doc)

    end
  end

end
