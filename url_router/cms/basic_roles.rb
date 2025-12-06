#frozen_string_literal: true

module Ns
  class Url_Cms_BasicRoles < AppBase

    before do
      pooul_user_only!
    end

    # 普尔默认创建的几个基类
    get '/default' do
      halt_ok data: Role::Basic.where(platform_merchant_id: nil).desc(:sort)
    end

    # 获取个性化基类
    get '/for_platform' do
      if params[:platform_merchant_id]
        halt_ok data: Role::Basic.where(platform_merchant_id: params[:platform_merchant_id]).desc(:sort)
      else
        halt_ok data: []
      end
    end

    # 创建个性化基类，必须传 platform_merchant_id ，否则就变成默认基类了...
    post '/?' do
      Merchant.find(@t[:platform_merchant_id]) # 必须要找得到平台商户才行，否则报错出去
      doc = Role::Basic.find(@t[:basic_id]).slice(:part, :use_for) + @t.slice(:basic_id, :name, :sort, :have_privs, :platform_merchant_id)
      Role::Basic.create!(doc)
      halt_ok
    end

    # 更新个性化基类
    put '/:id' do |id|
      halt_err :modify_forbidden if Merchant.where(role_id: id.to_i).first.present? || Role::Derivation.where(basic_id: id.to_i).first.present? # 如果有使用过这个个性化基类，就不让改
      # 不可以更新 platform_merchant_id 字段，否则改变归属了
      doc = Role::Basic.find(@t[:basic_id]).slice(:part, :use_for) + @t.slice(:basic_id, :name, :sort, :have_privs)
      Role::Basic.find(id).update!(doc)

      halt_ok
    end

    # 获取基类信息，可以是默认基类，也可以是个性化基类
    get '/:id' do |id|
      halt_ok data: Role::Basic.find(id)
    end

    # 删除基类信息，可以是默认基类，也可以是个性化基类
    delete '/:id' do |id|
      halt_err :modify_forbidden if Merchant.where(role_id: id.to_i).first.present? || Role::Derivation.where(basic_id: id.to_i).first.present? # 如果有使用过这个个性化基类，就不让改
      Role::Basic.find(id).destroy
      halt_ok
    end

  end
end
