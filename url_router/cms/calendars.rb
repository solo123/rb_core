#frozen_string_literal: true

module Ns
  class Url_Cms_Calendars < AppBase

    before do
      pooul_user_only!
    end

    # 查找整月数据
    get '/month' do
      halt_ok data: Calendar.where(year: params[:year], month: params[:month])
    end

    # 创建
    post '/?' do
      Calendar.create!(@t)
      halt_ok
    end

    # 编辑
    put '/:id' do |id|
      Calendar.find(id).update!(@t)
      halt_ok
    end

  end
end
