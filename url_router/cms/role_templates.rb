#frozen_string_literal: true

module Ns
  class Url_Cms_RoleTemplates < AppBase
    before do
      login_required!
    end

    # 创建
    post '/?' do
      pooul_user_only!

      RoleTemplate.create! @t
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      pooul_user_only!

      RoleTemplate.find(id).update! @t
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      pooul_user_only!

      RoleTemplate.find(id).destroy
      halt_ok
    end

    # 查询
    post '/search' do
      halt_ok data: RoleTemplate.where(@t).desc(:sort)
    end

    # 查询单条
    get '/:id' do |id|
      pooul_user_only!

      halt_ok data: RoleTemplate.find(id)
    end

  end
end
