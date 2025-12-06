# frozen_string_literal: true

module Ns
  class Url_Cms_SmsPacks < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      pooul_user_only!

      d = SmsPack.create! @t
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      pooul_user_only!

      SmsPack.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      pooul_user_only!

      d = SmsPack.find(id).tap { |e| e.update! @t }
      halt_ok data: d
    end

    # 获取所有
    get '/?' do
      halt_ok data: SmsPack.all
    end

    # 查询
    # get '/:id' do |id|
    #   d = SmsPack.find(id)
    #   halt_ok data: d
    # end

  end
end
