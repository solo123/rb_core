#frozen_string_literal: true

module Ns
  class PlasticOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :pay_order_id, type: BSON::ObjectId # 支付单id
    field :depart_id, type: Integer # 科室id
    field :category_id, type: Integer # 分类id
    field :sale_merchant_id, type: String # 卖方商户id
    field :middle_merchant_id, type: String # 渠道商户id
    field :user_id, type: Integer # 买方user_id

    belongs_to :pay_order
    belongs_to :category
    belongs_to :sale_merchant, :class_name => 'Ns::Merchant'
    belongs_to :middle_merchant, :class_name => 'Ns::Merchant'
    belongs_to :user

    index_unique :pay_order_id

    as_json_filter methods: %i[category_name user_info middle_merchant_info]

    def category_name
      category.name
    end

    def user_info
      user.try(:basic_info)
    end

    def middle_merchant_info
      middle_merchant&.basic_info
    end

    after_create do |s|
      if middle_merchant_id.present?
        # 获取category对应的分账比例
        rate = s.category.get_rate(s[:middle_merchant_id])
        po = s.pay_order
        buyer_fee = calc_trade_fee(po.total_fee, rate)
        # 医美的需要自动生成两条默认的分账信息
        # 给渠道的
        RoyaltyParam.create!({
          biz_id: po.id,
          trans_in: s[:middle_merchant_id],
          royalty_fee: buyer_fee,
          source: 3,
          status: 1
        })
        # 给医院的
        RoyaltyParam.create!({
          biz_id: po.id,
          trans_in: s[:sale_merchant_id],
          # royalty_fee: po.settle_fee - buyer_fee, # 手动结算时，分账发起对象不需要传金额，因为不知道最后是否要分账结算
          is_originator: true,
          is_trade_fee: true,
          source: 3,
          status: 1
        })
      end
    end

  end
end
