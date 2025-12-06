module Ns
  class PerinfoQue
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :que_guid, type: Integer
    field :answer_list, type: Array
    field :iss_display_order, type: Integer
    field :iss_guid, type: Integer
    field :iss_title, type: String
    field :iss_type, type: Integer

    def self.pull_ques m
      resp = RybUtils.perinfo_que_qry(m)
      if resp[:code] == 'DS00000'
        destroy_all
        Json(resp[:List]).each do |l|
          self.create!({
            que_guid: resp[:QueGuid],
            answer_list: l[:answerList],
            iss_display_order: l[:issDisplayOrder],
            iss_guid: l[:issGuid],
            iss_title: l[:issTitle],
            iss_type: l[:issType]
          })
        end
      end
    end

  end
end
