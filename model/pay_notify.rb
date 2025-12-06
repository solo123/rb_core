#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

# notify form-url-encoded content
# {
#   :accessOrderNo => "20170412060006132816",
#   :orderDate => "20170412",
#   :orderNo => "58edde98ffea0e78befcca98",
#   :productId => "0104",
#   :respCode => "0000",
#   :respDesc => "SUCCESS",
#   :subMerNo => "923010480010001",
#   :transAmt => "500",
#   :transId => "10"
# }

module Ns
  SLICE_LIST = %i(_id created_at updated_at)

  class PayNotify
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # field :_id, type: Integer, default: -> { AutoIncId.get_next(:PayNotify) }
    # as_json_filter without:, with:

    # field :orderDate, type: Date
    # field :respCode, type: String
    # field :respDesc, type: String
    # field :transAmt, type: Integer
    field :orig_doc, type: Hash, default: {}

    field :pay_order_id, type: BSON::ObjectId #, default: ->{ self[:orig_doc][pay_order_id_key_name]}

    belongs_to :pay_route, index: true#, counter_cache: true
    belongs_to :pay_order#, counter_cache: true

    def pay_order_id_key_name
      :out_trade_no
    end

    before_create do |s|
      s[:pay_order_id] = s[:orig_doc][pay_order_id_key_name]
    end

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    def relay
      k = self.short_class_name
      t = {
          url: pay_order.notify_url,
          doc: TranDoc.Constget(k).resp_translate(self).data_md5_sign!(pay_order.merchant.share_key)
      }
      if t[:doc][:data]
        if t[:doc][:data][:pay_type] == 'alipay.scan' && t[:doc][:data][:trade_state] == 8
          return # 有些中间状态的通知，不下发
        end
      end
      t[:doc].extract!(:debug_doc, :debug, :time_elapsed)
      NotifyJob.Constget(k).make!(t)
    end
  end

end

