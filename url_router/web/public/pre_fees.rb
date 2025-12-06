# frozen_string_literal: true

module Ns
  class Url_Web_Public_PreFees < AppBase

    # 根据传入商户id来查询所有可用预设金额
    get '/?' do
      m = Merchant.find(params[:merchant_id])
      pm_id = m.platform_merchant? ? m.id : m[:platform_merchant_id]
      halt_ok data: PreFee.enabled.where(platform_merchant_id: pm_id)
    end

  end
end
