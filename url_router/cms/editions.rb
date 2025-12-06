#frozen_string_literal: true

module Ns
  class Url_Cms_Editions < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      pooul_user_only!
      d = Edition.create!(@t)
      halt_ok data: d
    end

    # 更新
    put '/:id' do |id|
      pooul_user_only!
      Edition.find(id).update!(@t)
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      pooul_user_only!
      Edition.find(id).destroy
      halt_ok
    end

    # 查询
    get '/?' do
      data = Edition.where({})
      halt_ok data: page(data).without(:detail)
    end

    # 详情
    get '/:id/detail' do |id|
      halt_ok data: Edition.find(id)
    end

  end
end
