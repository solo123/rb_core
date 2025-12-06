#frozen_string_literal: true

module Ns
  class Url_Cms_OrderTypes < AppBase

    before do
      login_required!
    end

    # 查询平台下全部
    get '/all' do
      # halt_err :not_platform unless curr_merchant.platform_merchant?
      mid = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      halt_ok data: OrderType.where(platform_merchant_id: mid)
    end

    # 创建
    post '/?' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      ot = OrderType.create!({ name: @t[:name], platform_merchant_id: curr_mid })
      halt_ok data: ot
    end

    # 更新
    put '/:id' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?
      OrderType.where(platform_merchant_id: curr_mid).find(id).update!({ name: @t[:name] })
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?
      OrderType.where(platform_merchant_id: curr_mid).find(id).destroy
      halt_ok
    end

  end
end
