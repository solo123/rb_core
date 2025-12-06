#frozen_string_literal: true

module Ns
  class Url_Cms_RelationTradeOrders < AppBase
    before do
      login_required!

      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])

      desc_ids = Merchant.find(params[:merchant_id]).descendant_ids << params[:merchant_id]
      @mids = MerchantRelation.in(up_merchant_id: desc_ids).pluck(:sub_merchant_id)
    end

    # 查询关联商户的交易
    post '/search' do
      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info

      halt_ok data: page_by_created_at(qable)
    end

    # trade_id=***
    get '/trade_detail' do
      o = TradeOrder.find(params[:trade_id])
      # 20200616 add 验证所操作商户是否下级
      halt_err :privs_required unless o[:merchant_id].in?(@mids)

      data = {
        trade_order: o.as_json(except: []).merge(unreceived_fee: o.unreceived_fee),
        royalty_params: RoyaltyParam.where(biz_id: o.biz_id),
      }
      halt_ok data: data
    end

  end
end
