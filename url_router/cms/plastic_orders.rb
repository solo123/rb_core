#frozen_string_literal: true

module Ns
  class Url_Cms_PlasticOrders < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      po = PayOrder.find(@t[:pay_order_id])
      halt_err :not_manually_settle unless po[:manually_settle] # 除非是手动结算，否则抛错
      halt_err :already_settle if po[:settle_status] # 如果是已结算或者已退款状态，抛错

      if @t[:mobile]
        # 通过mobile找用户，不存在时创建一个user出来
        user = User.where(mobile: @t[:mobile]).first_update_or_create!(real_name: @t[:real_name])
        PlasticOrder.create!(@t.merge(user_id: user.id))
      else
        PlasticOrder.create!(@t)
      end
      halt_ok
    end

    # 修改
    put '/?' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      po = PayOrder.find(@t[:pay_order_id])
      halt_err :not_manually_settle unless po[:manually_settle] # 除非是手动结算，否则抛错
      halt_err :already_settle if po[:settle_status] # 如果是已结算或者已退款状态，抛错

      PlasticOrder.where(pay_order_id: @t[:pay_order_id]).destroy
      RoyaltyParam.where(biz_id: @t[:pay_order_id]).destroy
      if @t[:mobile]
        # 通过mobile找用户，不存在时创建一个user出来
        user = User.where(mobile: @t[:mobile]).first_update_or_create!(real_name: @t[:real_name])
        PlasticOrder.create!(@t.merge(user_id: user.id))
      else
        PlasticOrder.create!(@t)
      end
      halt_ok
    end

    # 搜索
    post '/search' do
      qable = PlasticOrder.includes(:pay_order).where(middle_merchant_id: params[:merchant_id]).desc(:created_at)

      data = qable.map do |o|
        royalty_param = RoyaltyParam.where(biz_id: o.pay_order.id, trans_in: params[:merchant_id]).first
        {
          plastic_order: o,
          royalty_param: royalty_param,
          pay_order: pay_order
        }
      end

      halt_ok data: data
    end

  end
end
