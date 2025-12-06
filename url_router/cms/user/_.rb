# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_User < AppBase

    before do
      login_required!
    end

    get '/privs' do
      pooul_user_only!
      halt_ok data: Privilege.all.each_with_object(Hash.default_arr) { |d, h| h[d[:target]] << d }
    end

    # 更新用户的当前商户
    put '/:uid/change_curr_merchant' do |uid|
      pooul_user_only!
      user = User.find(uid)
      halt_err :not_binded_merchant unless user.binded_merchant_ids.include?(@t[:merchant_id])
      user.update curr_merchant_id: @t[:merchant_id]
      halt_ok
    end

    # ?auth_code
    apost '/wechat_binding' do
      params[:auth_type] == 'wxminipg' ? async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid]) : async_wechat_auth(params[:auth_code])

      callback do |http|
        r = Json(http.response)

        # 暂时认为pc登录是一定会拿到unionid的，只测了一个微信号，没有多的微信号可以测了
        if r[:unionid].present?
          acct = SnsAccount::Wechat.where(id: r[:unionid]).first_update_or_create!(r)
          if acct.user?
            halt_err :already_binded, data: acct
          else
            curr_user.sns_accounts << acct
            curr_user.update wechat_binded: true
            # 小程序有unionid的情况下，需要解密前端传过来的数据，并更新到user
            if params[:auth_type] == 'wxminipg'
              data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
              acct.update(w_cache: {
                nick_name: data[:nickName],
                sex: data[:gender],
                avatar_url: data[:avatar_url]
              })
            end
            acct.fetch_user_info { halt_ok data: curr_user}
          end
        else
          # halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          # 小程序新用户没有unionid的情况，不能直接报错
          # pc暂时认为是一定有的
          data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
          if data.empty?
            halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          else
            acct = SnsAccount::Wechat.where(id: data[:unionId]).first_update_or_create!(r.merge(unionid: data[:unionId], w_cache: {
              nick_name: data[:nickName],
              sex: data[:gender],
              avatar_url: data[:avatar_url]
            }))
            if acct.user?
              halt_err :already_binded, data: acct
            else
              curr_user.sns_accounts << acct
              curr_user.update wechat_binded: true
              acct.fetch_user_info { halt_ok data: curr_user}
            end
          end
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # ?auth_code
    adelete '/wechat_binding' do
      check_unbind_permission!
      params[:auth_type] == 'wxminipg' ? async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid]) : async_wechat_auth(params[:auth_code])

      callback do |http|
        r = Json(http.response)

        # 暂时认为pc登录是一定会拿到unionid的，只测了一个微信号，没有多的微信号可以测了
        if r[:unionid].present?
          acct = SnsAccount::Wechat.where(id: r[:unionid]).first_update_or_create!(r)
          if acct.user == curr_user
            curr_user.sns_accounts.delete acct
            curr_user.unset :wechat_binded, :wechat_identify
            halt_ok
          else
            halt_err :not_same_user
          end
        else
          # halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          # 小程序新用户没有unionid的情况，不能直接报错
          # pc暂时认为是一定有的
          data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
          if data.empty?
            halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          else
            acct = SnsAccount::Wechat.where(id: data[:unionid]).first_update_or_create!(r.merge(unionid: data[:unionId], w_cache: {
              nick_name: data[:nickName],
              sex: data[:gender],
              avatar_url: data[:avatar_url]
            }))
            if acct.user == curr_user
              curr_user.sns_accounts.delete acct
              curr_user.unset :wechat_binded, :wechat_identify
              halt_ok
            else
              halt_err :not_same_user
            end
          end
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    post '/mobile_binding' do
      mobile_code_verify!
      curr_user.update mobile: @t[:mobile]
      halt_ok
    end

    delete '/mobile_binding' do
      check_unbind_permission!

      @t = params.slice('verify_code', 'verify_type').symbolize_keys
      mobile_code_verify! curr_user

      # curr_user.update mobile: nil
      User.where(id: curr_uid).update :$unset => {mobile: 1}, :$pull => {login_name: curr_user.mobile}
      halt_ok
    end

    post '/email_binding' do
      email_code_verify!
      curr_user.update email: @t[:email]
      halt_ok
    end

    delete '/email_binding' do
      check_unbind_permission!

      @t = params.slice('verify_code', 'verify_type').symbolize_keys
      email_code_verify! curr_user

      # curr_user.update email: nil
      User.where(id: curr_uid).update :$unset => {email: 1}, :$pull => {login_name: curr_user.email}

      halt_ok
    end

    # 用户所绑定的商户基本信息
    get '/binded_merchants' do
      halt_ok data: MerchantUserBinding.includes(:merchant).where(user_id: params[:user_id]).map { |mub|
        {
          _id: mub.merchant._id,
          short_name: mub.merchant.dig(:business, :short_name),
          binding_at: mub.created_at
        }
      }
    end

    # 合并用户
    post '/merge' do
      halt_err :already_binded if curr_user.wechat_binded
      acct = SnsAccount.find(@t[:acct_id])
      old_user = acct.user
      acct.user.update!(wechat_binded: false, wechat_identify: false)
      acct.update!(user_id: curr_uid)
      curr_user.update!(wechat_binded: true, wechat_identify: false)
      if @t[:binding_merge]
        MerchantUserBinding.where(user_id: old_user.id).each do |mub|
          curr_mub = MerchantUserBinding.where(user_id: curr_uid, merchant_id: mub.merchant_id).first
          if mub[:codes].present?
            # 非分销易类型权限
            if curr_mub.present?
              curr_mub.update!(code: (curr_mub[:codes].to_a | mub[:codes].to_a))
            else
              MerchantUserBinding.create!(user_id: curr_uid, merchant_id: mub.merchant_id, name: mub[:name], codes: mub[:codes].to_a)
            end
          else
            # 分销易类型权限
            if curr_mub.present?
              doc = { is_admin: (curr_mub[:is_admin] || mub[:is_admin]) }
              doc[:lack_privs] = (curr_mub[:lack_privs].to_a & mub[:lack_privs].to_a) unless curr_mub[:is_admin] || mub[:is_admin]
              curr_mub.update!(doc)
            else
              doc = { user_id: curr_uid, merchant_id: mub.merchant_id, is_admin: mub[:is_admin] }
              doc[:lack_privs] = mub[:lack_privs] unless mub[:is_admin]
              MerchantUserBinding.create!(doc)
            end
          end
        end
        old_user.update(curr_merchant_id: nil)
        MerchantUserBinding.where(user_id: old_user.id).destroy
      end
      halt_ok
    end

    get '/password_status' do
      halt_ok data: curr_user.password?
    end

    # 20190521 add 获取当前用户针对当前商户的权限
    get '/have_privs' do
      m = Merchant.find(curr_user.curr_merchant_id)
      mub = MerchantUserBinding.where(merchant_id: m.id, user: curr_uid).first
      halt_err :no_binding_msg if mub.blank?
      role = Role.find(m[:role_id])
      if mub[:is_admin] # 管理员
        # halt_ok data: role.get_privs
        halt_ok data: { is_admin: mub[:is_admin], privs: role.get_privs }
      else # 非管理员
        # halt_ok data: role.get_privs - mub[:lack_privs].to_a
        halt_ok data: { is_admin: mub[:is_admin], privs: role.get_privs - mub[:lack_privs].to_a }
      end
    end

    # 20210621 add 获取当前用户针对当前商户的权限，并返回商户信息，供其他系统调用
    get '/have_binded_privs' do
      m = Merchant.find(curr_user.curr_merchant_id)
      mub = MerchantUserBinding.where(merchant_id: m.id, user: curr_uid).first
      halt_err :no_binding_msg if mub.blank?
      role = Role.find(m[:role_id])

      if mub[:is_admin] # 管理员
        data = { is_admin: mub[:is_admin], privs: role.get_privs }
      else # 非管理员
        data = { is_admin: mub[:is_admin], privs: role.get_privs - mub[:lack_privs].to_a }
      end

      halt_ok data: data + { merchant_info: {
        _id: m.id,
        short_name: m.dig(:business, :short_name),
        platform_merchant_id: m[:platform_merchant_id],
        business_type: m[:business_type],
      } }
    end

    # 20190712 add 获取当前商户针对当前商户的权限code
    get '/get_codes' do
      m = Merchant.find(curr_user.curr_merchant_id)
      mub = MerchantUserBinding.where(merchant_id: m.id, user: curr_uid).first
      halt_err :no_binding_msg if mub.blank?

      halt_ok data: { codes: mub[:codes] }
    end

  end
end
