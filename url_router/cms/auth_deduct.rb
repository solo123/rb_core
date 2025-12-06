#frozen_string_literal: true

module Ns
  class Url_Cms_AuthDeduct < AppBase

    before do
      login_required!
    end

    get '/:mid/balance' do |mid|
      privs_required! mid, 'Bill/r'

      m = Merchant.find(mid)

      yq_config = m.platform_merchant[:yq_config]
      halt_err :yq_config_absence unless yq_config.present?
      resp = AuthDeduct.query_balance(m)
      if resp.dig('CMBC', 'responseHeader', 'status', 'code') == '0'
        if resp.dig('CMBC', 'xDataBody', 'balList', 'balInfo', 'state') == '1'
          halt_ok data: resp.dig('CMBC', 'xDataBody', 'balList', 'balInfo', 'avlBal')
        else
          halt_err msg: resp.dig('CMBC', 'xDataBody', 'balList', 'balInfo', 'errMsg')
        end
      else
        halt_err msg: resp.dig('CMBC', 'responseHeader', 'status', 'message')
      end
    end

    # get '/:mid/total_trade_fee' do |mid|
    #   privs_required! mid, 'Bill/r'

    #   m = Merchant.find(mid)
    #   mc = m.merchant_config

    #   target_m = Merchant.find(mc.auth_deduct_target)
    #   target_mc = target_m.merchant_config

    #   if target_mc.desc == 1 # 查看下级
    #     merchant_ids = target_m.descendant_ids
    #     pay_orders = PayOrder.in(merchant_id: merchant_ids)
    #   else # 查看本级
    #     pay_orders = PayOrder.where(merchant_id: target_m.id)
    #   end

    #   from = Date.current.yesterday
    #   to = Date.current
    #   total_trade_fee = 0
    #   pay_orders.where(trade_state: 0).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
    #     total_trade_fee += (po.total_fee.to_d * (mc.try(:deduct_rate).to_d / 10000)).round
    #   end

    #   halt_ok data: total_trade_fee
    # end

  end
end
