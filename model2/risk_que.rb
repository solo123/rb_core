module Ns
  class RiskQue
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :answers_list, type: Array
    field :question, type: String

    def self.pull_ques m
      resp = RybUtils.risk_que_qry(m)
      if resp[:code] == 'DS00000'
        destroy_all
        Json(resp[:QuestionsList]).each do |l|
          self.create!({
            answers_list: l[:AnswersList],
            question: l[:Question]
          })
        end
      end
    end

  end
end
