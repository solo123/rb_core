#frozen_string_literal: true

module Ns
  class Url_Cms_Mby_Merchants < AppBase

    before do
      login_required!
    end

    # 美宝易搜索
    post '/search' do
      privs_required! curr_mid, 'Merchant/s'

      begin_at = Date.current.at_beginning_of_month.beginning_of_day
      finish_at = Date.current.at_end_of_month.end_of_day

      data = poc_merchant.descendants.can_use.where(@t).desc(:created_at).map do |m|
        curr_month = RoyaltyParam.where(trans_in: m.id, :created_at.gt => begin_at, :created_at.lt => finish_at).sum(&:royalty_fee)
        wait_for_split = RoyaltyParam.where(trans_in: m.id, status: 1).sum(&:royalty_fee)
        m.merge(curr_month: curr_month, wait_for_split: wait_for_split)
      end
      halt_ok data: data
    end

  end
end
