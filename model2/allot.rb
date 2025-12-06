# frozen_string_literal: true

module Ns
  class Allot
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :payer_merchant_id, type: String # 划拨人id
    field :bank_card_id, type: Integer # 划拨银行卡id

    field :total_fee, type: Integer, default: 0
    field :status, type: Integer, default: 1 # 1 初始化 2 已制单 3 取消
    field :make_at, type: Time
    field :memo, type: String

    belongs_to :payer_merchant, class_name: 'Ns::Merchant', foreign_key: :payer_merchant_id
    belongs_to :bank_card

    validates :total_fee, numericality: { only_integer: true, greater_than: 0 }
    validates :payer_merchant_id, :bank_card_id, presence: true

    before_create do |s|
      s[:payer_merchant_info] = Merchant.find(s.payer_merchant_id).basic_info if payer_merchant_id.present?
      s.merge!(BankCard.find(s.bank_card_id).slice(:owner_name, :account_num, :bank_full_name)) if bank_card_id.present?
    end

    after_update do |s|
      # 如果状态更新为制单成功，需要减划拨人的余额。先直接减，后期再接银行接口
      if status_changed? && status == 2
        BalanceAccount.log(
          biz_id:      s.id,
          biz_type:    9,
          amount:      -s.total_fee,
          trade_at:    s.make_at,
          merchant_id: s[:payer_merchant_id],
          account_type: 1,
        )
      end
    end

  end
end
