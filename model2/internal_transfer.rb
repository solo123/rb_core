# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class InternalTransfer
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    # as_json_filter without:, with:
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }

    field :payer_merchant_id, type: String #付款人
    field :payee_merchant_id, type: String #收款人

    field :amount, type: Integer, default: 0
    field :trade_fee, type: Integer, default: 0 #手续费

    field :transfer_type, type: String #划账业务类型

    field :voucher, type: String #转账凭证
    field :remarks, type: String
    field :platform_merchant_id, type: String

    #field :operator_merchant_id, type: String #操纵此项转帐的id
    field :status, type: Boolean, default: false #转帐成功失败标志。

    belongs_to :payer_merchant, class_name: 'Ns::Merchant', foreign_key: :payer_merchant_id
    belongs_to :payee_merchant, class_name: 'Ns::Merchant', foreign_key: :payee_merchant_id

    validates :amount, numericality: { only_integer: true, greater_than: 0 }
    validates :trade_fee, numericality: { only_integer: true }
    # validates :payer_merchant_id, :payee_merchant_id, presence: true

    before_create do |s|
      s[:payer_level_code] = Merchant.find(s.payer_merchant_id).level_code if payer_merchant_id.present?
      s[:payee_level_code] = Merchant.find(s.payee_merchant_id).level_code if payee_merchant_id.present?
    end

    after_create do |s|
      # 20181212 add 冗余trade_order
      TradeOrder.internal_transfer_add(s)
    end

    def payer_merchant_info
      payer_merchant_id.present? ? Merchant.find(payer_merchant_id).basic_info : {}
    end

    def payer_parent_merchant_info
      payer_merchant_id.present? ? Merchant.find(payer_merchant_id).parent.basic_info.rename_keys(TradeOrder::ParentMerchantKeys) : {}
    end

    def platform_merchant_info
      Merchant.find(platform_merchant_id).basic_info.rename_keys(TradeOrder::PlatformMerchantKeys)
    end

    def payee_merchant_info
      payee_merchant_id.present? ? Merchant.find(payee_merchant_id).basic_info : {}
    end

    def payee_parent_merchant_info
      payee_merchant_id.present? ? Merchant.find(payee_merchant_id).parent.basic_info.rename_keys(TradeOrder::ParentMerchantKeys) : {}
    end
  end
end

__END__
{
    "payer_merchant_id"
    "payee_merchant_id"
    "amount":  #转账金额
    "trade_fee" #转账手续费
    "transfer_type": #划账业务类型
    "voucher": 转账凭证
    "remarks" #备注
}
