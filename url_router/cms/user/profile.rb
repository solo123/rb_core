# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_User_Profile < AppBase

    before do
      login_required!
    end

    get '/?' do
      mub = MerchantUserBinding.where(user_id: curr_uid, merchant_id: curr_user.curr_merchant_id).first
      halt_ok data: curr_user.merge(rec_subnotice: mub.try(:rec_subnotice), rec_au_audit: mub.try(:rec_au_audit))
    end

    put '/?' do
      curr_user.update! @t.except(*User::Tlist)
      halt_ok data: curr_user
    end

    # 对比传入的unionid和user_ids的sns_account是不是对的上
    post '/check_sns' do
      result = false
      sns_accounts = SnsAccount::Wechat.in(user_id: @t[:user_ids]).all.to_a
      sns_accounts.each do |sns|
        if sns.id == @t[:unionid]
          result = true
          break
        end
      end
      halt_ok data: result
    end

    # 更新当前用户的sns_account信息
    put '/sns_account' do
      sns = SnsAccount::Wechat.where(user_id: curr_uid).first
      if sns.present?
        sns.update(@t.slice(:wx_minipg_openid, :wx_mp_openid, :wx_web_openid))
        halt_ok
      else
        halt_err :without_sns_account
      end
    end

    # 更新当前用户针对他的当前商户的绑定关系字段
    put '/curr_merchant_binding' do
      mub = MerchantUserBinding.where(user_id: curr_uid, merchant_id: curr_user.curr_merchant_id).first
      mub.update(@t.slice(:rec_subnotice, :rec_au_audit))
      halt_ok
    end

    # {
    #     "old_password":"" #原密码，如果是创建密码则不需要提供旧密码
    #     "password":"" #新密码，前端需验证两次新密码一致
    # }
    put '/password' do
      halt_err :old_pass_incorrect if curr_user.password? && digest_md5(@t[:old_password].to_s + curr_user.salt.to_s) != curr_user[:password]
      if PasswordRegexp.match(@t[:password])
        curr_user.update!(password: @t[:password], change_pwd_tip: true)
        curr_user.logout
        halt_ok
      else
        halt_err :password_format_err
      end
    end

  end
end
