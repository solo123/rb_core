#frozen_string_literal: true

module Ns
  class Url_Cms_IpBlacks < AppBase

    before do
      pooul_user_only!
    end

    # 新建
    post '/?' do
      IpBlack.create!(@t)
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      IpBlack.find(id).destroy
      halt_ok
    end

    # 搜索
    post '/search' do
      d = IpBlack.where(@t)
      halt_ok data: page(d)
    end

  end
end
