# frozen_string_literal: true

module Ns
  class Url_Cms_WxConfigs < AppBase

    before do
      # login_required!
      pooul_user_only!
    end

    # 创建
    post '/?' do
      d = WxConfig.create! @t
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      WxConfig.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      d = WxConfig.find(id).tap { |e| e.update! @t }
      halt_ok data: d
    end

    # 查询所有
    get '/?' do
      halt_ok data: WxConfig.where({})
    end

  end
end
