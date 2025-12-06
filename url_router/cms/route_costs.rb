# frozen_string_literal: true

module Ns
  class Url_Cms_RouteCosts < AppBase

    before do
      pooul_user_only!
    end

    # 查询
    get '/all' do
      halt_ok data: RouteCost.where({})
    end

    # 创建
    post '/?' do
      d = RouteCost.create(@t)
      halt_ok data: d
    end

    # 更新
    put '/:id' do |id|
      RouteCost.find(id).update(@t)
      halt_ok
    end
    
    # 删除
    delete '/:id' do |id|
      RouteCost.find(id).destroy
      halt_ok
    end
  
  end
end
