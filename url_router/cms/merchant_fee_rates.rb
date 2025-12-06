#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
#
module Ns
  class Url_Cms_MerchantFeeRates < AppBase
    # warn: 要检查：platform_merchant_id, sub_merchant_id, 防止数据恶意篡改。
    
    # 创建
    post '/?' do
      m = poc_merchant
      privs_required! m, 'MerchantFeeRate/c'
      d = m.merchant_fee_rates.create! @t
      halt_ok data: d
    end
    
    # 删除
    delete '/:id' do |id|
      rt = MerchantFeeRate.find(id)
      privs_required! rt[:merchant_id], 'MerchantFeeRate/d'
      rt.destroy
      halt_ok
    end
    
    # 修改
    put '/:id' do |id|
      rt = MerchantFeeRate.find(id)
      privs_required! rt[:merchant_id], 'MerchantFeeRate/u'
      rt.update @t
      halt_ok
    end
    
    # 查询信息
    get '/:id' do |id|
      rt = MerchantFeeRate.find(id)
      privs_required! rt[:merchant_id], 'MerchantFeeRate/r'
      halt_ok data: rt
    end
    
    # 查询某商户下的所有的信息
    get '/?' do
      m = poc_merchant
      privs_required! m, 'MerchantFeeRate/c'
      halt_ok data: m.merchant_fee_rates
    end
  
  end
end
