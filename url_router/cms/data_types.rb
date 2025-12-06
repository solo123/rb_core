#frozen_string_literal: true

module Ns
  class Url_Cms_DataTypes < AppBase

    before do
      login_required!
    end
    
    # 查询平台下全部
    get '/all' do
      data_type = params[:data_type]
      mid = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      halt_ok data: DataType.Constget(data_type.downcase).where(platform_merchant_id: mid)
    end

    # 创建
    post '/?' do
      data_type = params[:data_type]
      halt_err :not_platform unless curr_merchant.platform_merchant?
      dt = DataType.Constget(data_type.downcase).create!({ name: @t[:name], platform_merchant_id: curr_mid })
      halt_ok data: dt
    end

    # 更新
    put '/:id' do |id|
      data_type = params[:data_type]
      halt_err :not_platform unless curr_merchant.platform_merchant?
      DataType.Constget(data_type.downcase).where(platform_merchant_id: curr_mid).find(id).update!({ name: @t[:name] })
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      data_type = params[:data_type]
      halt_err :not_platform unless curr_merchant.platform_merchant?
      DataType.Constget(data_type.downcase).where(platform_merchant_id: curr_mid).find(id).destroy
      halt_ok
    end
  
  end
end
