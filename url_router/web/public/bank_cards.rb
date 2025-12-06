# frozen_string_literal: true

module Ns
  class Url_Web_Public_BankCards < AppBase

    # 创建银行卡，收银台需求，为了免登陆
    post '/?' do
      if params[:trade_id].present?
        o = PayOrder.find(params[:trade_id])
        m = o.merchant
      else
        m = Merchant.find(params[:merchant_id])
      end
      d = m.bank_cards.create! @t
      halt_ok data: d
    end

    # 修改银行卡，免登陆
    put '/:id' do |id|
      if params[:trade_id].present?
        o = PayOrder.find(params[:trade_id])
        m = o.merchant
      else
        m = Merchant.find(params[:merchant_id])
      end
      d = m.bank_cards.find(id)
      d.update! @t
      halt_ok
    end

    # 查询某商户下的所有的银行卡信息，收银台需求，为了免登陆
    get '/?' do
      if params[:trade_id].present?
        o = PayOrder.find(params[:trade_id])
        m = o.merchant
      else
        m = Merchant.find(params[:merchant_id])
      end
      halt_ok data: m.bank_cards.desc(:priority)
    end

    # 查询card_bin信息
    post '/search_card_bin' do
      halt_ok data: CardBin.search_for_card(@t[:account_num])
    end

  end
end
