#frozen_string_literal: true

module Ns
  class Url_Cms_DerivationRoles < AppBase

    before do
      login_required!
    end

    # 派生类列表
    get '/?' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:platform_merchant_id])
      roles = Role::Derivation.where(use_for: params[:use_for], platform_merchant_id: params[:platform_merchant_id])
      halt_ok data: roles.desc(:sort)
    end

    # 获取基类
    get '/basics' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:platform_merchant_id])
      # 如果有个性化基类，要优先取个性化基类
      # 取入驻商户用的，因为派生的时候，只需要派生适用于入驻商户的
      roles = Role::Basic.where(use_for: params[:use_for], platform_merchant_id: params[:platform_merchant_id])
      if roles.blank?
        roles = Role::Basic.where(use_for: params[:use_for], platform_merchant_id: nil)
      end
      halt_ok data: roles.desc(:sort)
    end

    # 获取派生类（创建商户时用）
    get '/derivations' do
      # 取法优先级：派生类 > 个性化基类 > 默认基类
      roles = Role::Derivation.where(use_for: params[:use_for], platform_merchant_id: params[:platform_merchant_id])
      if roles.blank?
        roles = Role::Basic.where(use_for: params[:use_for], platform_merchant_id: params[:platform_merchant_id])
        if roles.blank?
          roles = Role::Basic.where(use_for: params[:use_for], platform_merchant_id: nil)
        end
      end
      halt_ok data: roles.desc(:sort)
    end

    # 创建派生类，必须传 platform_merchant_id
    post '/?' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(@t[:platform_merchant_id])
      Merchant.find(@t[:platform_merchant_id]) # 必须要找得到平台商户才行，否则报错出去
      doc = Role::Basic.find(@t[:basic_id]).slice(:part, :use_for) + @t.slice(:basic_id, :name, :sort, :lack_privs, :platform_merchant_id)
      Role::Derivation.create!(doc)
      halt_ok
    end

    # 更新派生类
    put '/:id' do |id|
      halt_err :modify_forbidden if Merchant.where(role_id: id.to_i).first.present? # 如果有商户使用过这个派生类，就不让改
      # 不可以更新 platform_merchant_id 字段，否则改变归属了
      doc = Role::Basic.find(@t[:basic_id]).slice(:part, :use_for) + @t.slice(:basic_id, :name, :sort, :lack_privs)
      r = Role::Derivation.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(r[:platform_merchant_id])
      r.update!(doc)

      halt_ok
    end

    # 获取派生类
    get '/:id' do |id|
      r = Role::Derivation.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(r[:platform_merchant_id])
      halt_ok data: r
    end

    # 删除派生类
    delete '/:id' do |id|
      halt_err :modify_forbidden if Merchant.where(role_id: id.to_i).first.present? # 如果有商户使用过这个派生类，就不让改
      r = Role::Derivation.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(r[:platform_merchant_id])
      r.destroy
      halt_ok
    end

  end
end
