module Ns
  class FundIcm
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:FundIcm) }
    field :arby_7, type: Float
    field :profit_per_acc, type: Float
    field :nav_date, type: Date

    belongs_to :fund_lab

    def basic_info
      {
        arby_7: self.arby_7,
        profit_per_acc: self.profit_per_acc,
        nav_date: self.nav_date
      }
    end

  end
end
