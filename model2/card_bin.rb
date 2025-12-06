# frozen_string_literal: true

module Ns
  class CardBin
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:Cardbin) }

    field :organ_code, type: String # 发卡行机构代码
    field :bank_name, type: String # 发卡行名称
    field :card_length, type: Integer # 主账号长度
    field :bin, type: String # 卡bin
    field :is_union, type: Boolean # 是否银联品牌卡 false/true 0 非银联 1 银联
    field :card_type, type: Integer # 卡种 1 借记卡 2 贷记卡 3 准贷记卡 4 预付卡
    field :support_zt_quick, type: Boolean, default: false # 是否支持中投快捷
    field :support_ztdf, type: Boolean, default: false # 是否支持中投代付
    field :support_settle_center, type: Boolean, default: false # 是否支持结算中心代收

    before_create do |s|
      s[:support_ztdf] = true if s[:is_union] # 银联类的中投代付都支持
    end

    def self.search_for_card card
      bins = [
        card[0, 2],
        card[0, 3],
        card[0, 4],
        card[0, 5],
        card[0, 6],
        card[0, 7],
        card[0, 8],
        card[0, 9],
        card[0, 10],
      ].compact_blank
      bins.map!{ |bin| [{ bin: bin }] }
      CardBin.or(*bins).where(card_length: card.length).first
    end
    
  end
end
