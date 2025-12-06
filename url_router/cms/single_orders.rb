#frozen_string_literal: true

module Ns
  class Url_Cms_SingleOrders < AppBase

    before do
      if !env['REQUEST_URI'].start_with?('/cms/single_orders/show')
        login_required!
      end
    end

    # 创建多条简易账单
    post '/multi_create' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      m = curr_merchant.descendants.find(params[:merchant_id])

      data = @t[:data].map do |d|
        SingleOrder.create!({
          merchant_id: m.id,
          total_fee: d[:total_fee].to_i,
          order_at: d[:order_at],
          mch_single_id: d[:mch_single_id],
          notify_url: @t[:notify_url],
        }.compact_blank)
      end

      halt_ok data: data
    end

    # 更新单条支付状态
    put '/:id/pay_status' do |id|
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      d = SingleOrder.where(platform_merchant_id: curr_mid).find(id)

      halt_err :already_paid if d.pay_status

      d.update!({
        pay_status: true,
        order_at: (@t[:order_at].presence || Time.current),
        remark: (@t[:remark].presence || '后台更改支付状态'),
      })
      halt_ok data: d
    end

    # 平台查询旗下所有
    get '/all' do
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
      d = SingleOrder.where(platform_merchant_id: curr_mid)

      halt_ok data: page(d)
    end

    # 商户查询自己的简易账单
    get '/show' do
      m = Merchant.find(params[:merchant_id])
      sos = SingleOrder.where(merchant_id: m.id)

      sos = sos.where(pay_status: params[:pay_status]) if params[:pay_status]
      
      halt_ok data: sos
    end

  end
end
