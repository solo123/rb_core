# frozen_string_literal: true

module Ns
  class Feedback
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :content, type: String # 答案内容
    field :contact_info, type: String # 联系方式

    belongs_to :user
    belongs_to :merchant

    class Loan < self; end
    class Suggest < self; end

  end
end
