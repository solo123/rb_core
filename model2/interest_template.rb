# frozen_string_literal: true

module Ns
  class InterestTemplate

    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:InterestTemplate) }

    field :name, type: String # 名称
    field :cycle_type, type: Integer # 计息类型 1 等额本息 2 本额本金 3 先息后本（按月付息，到期一次还本） 4 先息后本（按月付息，到期一次还本）
    field :year_rate, type: Integer # 年利率，百万分之
    field :have_punish, type: Boolean # 是否有罚息
    field :punish_type, type: Integer # 罚息规则 1 逾期本金+逾期利息 2 逾期本金 3 全额本金+全额利息 4 全额本金
    field :punish_rate, type: Integer # 罚息日利率，百万分之
    field :punish_name, type: String # 罚息名称
    field :have_break, type: Boolean # 是否有违约金
    field :break_type, type: Integer # 违约金规则 1 逾期本金+逾期利息 2 逾期本金 3 全额本金+全额利息 4 全额本金
    field :break_rate, type: Integer # 违约金日利率，百万分之
    field :repay_order, type: Array # 还款顺序 1 本金 2 利息 3 罚息 4 违约金

    belongs_to :platform_merchant, index: true

  end
end
