module Ns
  class FundLab
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:FundLab) }
    field :name, type: String
    field :code, type: String
    field :fund_type, type: Integer
    field :opr_mode, type: Integer
    field :manager, type: String
    field :trustee, type: String
    field :estab_at, type: Date
    field :serv_tel, type: String
    field :invest_target, type: String
    field :aa_state, type: String
    field :risk_state, type: String
    field :agreement, type: Array
    # 每日新更新的收益情况
    field :arby_7, type: Float
    field :profit_per_acc, type: Float
    field :nav_date, type: Date

    has_many :fund_icms

    def get_info m
      resp = RybUtils.prod_info_qry(m)
      Json(resp[:List]).each do |l|
        if self.code == l[:ProdSubId] && self.nav_date&.strftime('%Y%m%d') != l[:NavDate]
          self.fund_icms << FundIcm.create!(arby_7: self.arby_7, profit_per_acc: self.profit_per_acc, nav_date: self.nav_date)
          self.update(arby_7: l[:AnnualReturnBy7], profit_per_acc: l[:ProfitPerAcc], nav_date: l[:NavDate])
        end
      end
    end

    def self.get_his_info m
      all.each do |f|
        doc = {
          ProdSubId: f.code,
          StartDate: (Time.current - 30.days).strftime('%Y%m%d'),
          EndDate: Time.current.strftime('%Y%m%d')
        }
        resp = RybUtils.prod_his_info_qry(m, doc)
        Json(resp[:List]).each do |l|
          if l[:ProdSubId] == f.code
            f.fund_icms << FundIcm.create!(arby_7: l[:AnnualReturnBy7], profit_per_acc: l[:ProfitPerAcc], nav_date: l[:NavDate])
          end
        end
      end
    end

  end
end
