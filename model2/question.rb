# frozen_string_literal: true

module Ns
  class Question
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :version, type: Integer # 版本
    field :title, type: String # 题目
    field :answer_type, type: Integer # 答案类型 1: 单选 2: 多选 3: 填空
    field :answers, type: String # 可选择的答案集

    belongs_to :user

    class Loan < self; end

  end
end
