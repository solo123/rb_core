# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Web_User_Recover < AppBase
    
    # {
    #     "mobile": ,
    #     "verify_type": 0,
    #     "verify_code": ,
    #     "password":
    # }
    #
    put '/mobile' do
      mobile_code_verify!
      if PasswordRegexp.match(@t[:password])
        User.find_by(mobile: @t[:mobile]).update password: @t[:password]
        halt_ok
      else
        halt_err :password_format_err
      end
    end
    
    put '/email' do
      email_code_verify!
      if PasswordRegexp.match(@t[:password])
        User.find_by(email: @t[:email]).update password: @t[:password]
        halt_ok
      else
        halt_err :password_format_err
      end
    end

    # ?auth_code=****
    aput '/wechat' do
      async_wechat_auth(params[:auth_code])
      
      callback do |http|
        r = Json(http.response)
        
        if r[:unionid].present?
          acct = SnsAccount::Wechat.where(id: r[:unionid]).first_update_or_create!(r)
          if acct.user?
            if PasswordRegexp.match(@t[:password])
              acct.user.update password: @t[:password]
              halt_ok data: acct.user
            else
              halt_err :password_format_err
            end
          else
            halt_err :no_user_bind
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
