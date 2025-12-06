# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_User_Destroy < AppBase

    before do
      login_required!
    end

    post '/user_name' do
      # u = User.find_by(status: true, user_name: @t[:user_name], password: digest_md5(@t[:password]))
      u = User.auth_by_password(login_name: @t[:user_name], password: @t[:password])
      halt_err :password_incorrect unless u

      if u.mobile? || u.email? || u.wechat_binded?
        halt_err :destroy_failed_due_to_other_bindings
      end
      u == curr_user && u.destroy
      halt_ok
    end

    post '/mobile' do
      halt_err :password_incorrect if password_verify_fail?
      mobile_code_verify! curr_user
      curr_user.destroy
      halt_ok
    end

    post '/email' do
      halt_err :password_incorrect if password_verify_fail?
      email_code_verify! curr_user
      curr_user.destroy
      halt_ok
    end

    apost '/wechat' do
      if password_verify_fail?
        halt_err :password_incorrect
      else
        async_wechat_auth(params[:auth_code])

        callback do |http|
          r = Json(http.response)

          if r[:unionid].present?
            acct = SnsAccount::Wechat.where(id: r[:unionid]).first_update_or_create!(r)
            if acct.user == curr_user
              curr_user.destroy
              halt_ok
            else
              halt_err :different_user_err
            end
          else
            halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          end
        end

        errback do |debug_doc|
          halt_err :wechat_fail, debug: debug_doc
        end
      end
    end
  end
end
