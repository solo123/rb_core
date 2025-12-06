# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class MerchantFeeRate
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
    field :channel_name, type: String
    field :channel_num, type: String
    field :pay_type, type: Array, default: []
    field :fee_rate, type: Integer, default: 0
    field :settle_rate, type: Float, default: 0
    field :tenant_settle_rate, type: Float, default: 0

    belongs_to :merchant
    index merchant_id: 1, pay_type: 1
  end
end

__END__
{
   "_id": NumberInt(12),
   "channel_name": "wechat",
   "channel_num": "1322054701",
   "pay_type": [
     "wechat.micro",
     "wechat.scan",
     "wechat.jsapi"
  ],
   "fee_rate": NumberInt(30),
   "settle_rate": NumberInt(50),
   "merchant_id": "5399355381712172",
   "updated_at": ISODate("2018-07-06T07:09:39.697Z"),
   "created_at": ISODate("2018-07-06T07:09:39.697Z")
}
