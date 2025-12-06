# frozen_string_literal: true

module Ns
  class Order

    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :status, type: Integer, default: -1 # -1 待审核 0 待支付 1 分期付款中 2 已支付 3 已取消 4 已终止
    field :mch_order_id, type: String # 自定义订单编号
    field :contract_num, type: String # 合同编号
    field :total_fee, type: Integer # 总金额
    field :is_period, type: Boolean # 是否分期
    field :period_type, type: Integer # 分期方式 1 利息模板 2 自定义
    field :period_num, type: Integer # 分期期数
    field :start_at, type: Date # 起始日期
    field :start_repay_at, type: Date # 起始还款日
    field :remark, type: String # 备注
    # field :interest_template_back, type: Hash # 备份下来的利息模板

    has_many :credit_orders

    # belongs_to :interest_template
    belongs_to :order_type, index: true
    belongs_to :merchant, index: true

    before_create do |s|
      s[:merchant_short_name] = merchant.business[:short_name]
      s[:parent_merchant_id] = merchant.parent_id
      s[:platform_merchant_id] = merchant.platform_merchant_id
    end

    after_update do |s|
      if status_changed? && status == 0
        # 审核通过，变成待支付，需要建立账单
        cos = []
        s[:credit_order_temps].each_with_index do |co, i|
          doc = {
            merchant_id: s.merchant_id,
            order_id: s._id,
            mch_credit_id: s.mch_order_id + '.' + (i + 1).to_s,
            start_at: co[:start_at],
            expire_at: co[:expire_at],
            body: s.remark,
            total_fee: co[:capital_fee] + co[:interest_fee],
            capital_fee: co[:capital_fee],
            interest_fee: co[:interest_fee],
          } + s[:interest_template_back].symbolize_keys.slice(:have_punish, :punish_type, :punish_rate, :punish_name, :have_break, :break_type, :break_rate, :repay_order)
          co = CreditOrder.create!(doc)
          cos << co
        end
        # 20211130 因为加入了总剩余本金的计算，需要把所有账单生成后，再计算往期
        cos.each do |co|
          # 需要计算之前的逾期
          if co.expire_at < Date.current
            doc = co.calc_punish_and_break
            day_count = (Date.current - co.expire_at).to_i
            co.update(punish_fee: co.punish_fee.to_i + doc[:need_punish_fee] * day_count) if doc[:need_punish_fee] > 0
            co.update(break_fee: co.break_fee.to_i + doc[:need_break_fee] * day_count) if doc[:need_break_fee] > 0
          end
        end
      end
      if status_changed? && status == 4
        # 终止状态，把对应账单都标为已取消
        credit_orders.where(status: -1).each { |co| co.update!(status: 3) }
      end
    end

    DAY_SUM = {}

  end
end
