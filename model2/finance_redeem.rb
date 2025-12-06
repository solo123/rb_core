module Ns
  class FinanceRedeem
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :subject, type: Integer # 转账方式 1-实时 2-T+1
    field :channel_jnl_no, type: String # 流水号
    field :amount, type: Integer # 金额 分
    field :state, type: Integer, default: -1 # 1-处理中 2-成功 3-失败
    field :resp_code, type: String # 返回code
    field :message, type: String # 返回信息

    belongs_to :merchant, index: true, inverse_of: nil

    validates_presence_of :channel_jnl_no
    index_unique :channel_jnl_no

    before_create do |s|
      s[:platform_merchant_id] = s.merchant.dig(:platform_merchant_id)
    end

  end
end
