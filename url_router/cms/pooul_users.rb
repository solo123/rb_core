# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_PooulUsers < AppBase

    before do
      pooul_superuser_only!
    end

    # 创建
    post '/?' do
      d = User::PooulUser.create! @t
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      User::PooulUser.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      d = User::PooulUser.find(id).tap { |e| e.update! @t }
      halt_ok data: d
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      User::PooulUser.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end

    # 查询
    get '/:id' do |id|
      d = User::PooulUser.find(id)
      halt_ok data: d
    end

    # 搜索
    post '/search' do
      halt_ok data: User::PooulUser.where(@t || {})
    end

  end
end
