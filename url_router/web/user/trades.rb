#frozen_string_literal: true

module Ns
  class Url_Web_User_Trades < AppBase

    before do
      login_required!
    end

    # 个人付款者自己的付款记录汇总
    post '/summary' do
      qdoc  = { :trade_state.in => [0, 1], created_at: params_time_range }
      if @t[:openid].present?
        qable = PayOrder.includes(:merchant).where(qdoc).or({ openid: @t[:openid] }, { sub_openid: @t[:openid] })
      elsif @t[:buyer_id].present?
        qable = PayOrder.includes(:merchant).where(qdoc).where(buyer_id: @t[:buyer_id])
      else
        halt_ok data: { total_count: 0, total_fee: 0, }
      end

      data = {
        total_count: qable.count,
        total_fee: qable.sum(:total_fee),
      }

      halt_ok data: data
    end

    # 个人付款者自己的付款记录搜索
    post '/search' do
      qdoc  = { :trade_state.in => [0, 1], created_at: params_time_range }
      if @t[:openid].present?
        qable = PayOrder.includes(:merchant).where(qdoc).or({ openid: @t[:openid] }, { sub_openid: @t[:openid] })
      elsif @t[:buyer_id].present?
        qable = PayOrder.includes(:merchant).where(qdoc).where(buyer_id: @t[:buyer_id])
      else
        halt_ok data: []
      end

      halt_ok data: page(qable)
    end

    #trade_id=***
    get '/trade_detail' do
      o = PayOrder.find(params[:trade_id])
      m = o.merchant
      po_items = Item::PayOrder.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id)).desc(:sort).all
      h = o.as_json
      doc = {
        pay_order: h,
        items: po_items,
      }
      halt_ok data: doc
    end

  end
end
