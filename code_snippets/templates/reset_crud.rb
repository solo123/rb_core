#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
#
module Ns
  class Url_Internal_Cms_PayRoutes < AppBase
    before do
    end
    
    # 创建
    post '/?' do
      d = PayRoute.create @t
      halt_ok data: d
    end
    
    # 删除
    delete '/:id' do |id|
      PayRoute.find(id).destroy
      halt_ok
    end
    
    # 修改
    put '/:id' do |id|
      d = PayRoute.find(id).tap { |e| e.update @t }
      halt_ok data: d
    end
    
    # 查询信息
    get '/:id' do |id|
      d = PayRoute.find(id)
      halt_ok data: d
    end
    
    # 查询某商户下的所有的信息
    get '/?' do
      m = Merchant.find(params[:merchant_id])
      halt_ok data: m.pay_routes
    end
  
  end
end
