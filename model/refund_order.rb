#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class RefundOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    #field :_id, type: Integer, default: -> {AutoIncId.get_next(self.class.name)}
    # as_json_filter without:, with:
    field :mch_refund_id, type: String  #商户自己的退款单号
    field :refund_fee, type: Integer #退款金额
    field :refund_reason, type: String
    field :ch_refund_id, type: String
    field :ch_trans_id, type: String
    field :status, type: Integer, default: -2 #退款状态
    validates_presence_of  :merchant_id, :refund_fee
    validates_numericality_of :refund_fee, only_integer: true, greater_than: 0

    belongs_to :pay_order, index: true
    index({merchant_id: 1, mch_refund_id: 1}, unique: true)

    def refund
      pay_order.pay_route.tap {|s| s.send __method__, self }
    end

    def refund_query
      pay_order.pay_route.tap {|s| s.send __method__, self }
    end

    def doc_for_refund
      pay_order.doc_for_refund(self)
    end

    def doc_for_refund_query
      pay_order.doc_for_refund_query(self)
    end

    def url_for(act)
      pay_order.url_for(act)
    end

    # def translate_refund_doc(resp_doc)
    #   pay_order.translate_refund_doc(resp_doc, self)
    # end
  end
end
