# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Web_User_Registry < AppBase
  
    # 用户名密码注册
    # {
    #     "user_name":"", #用户名【5至32位，可使用字母、数字、下划线，用户名不可为手机号码格式】
    #     "password":"" # 前端需验证两次密码是否一致，【使用 8 个或更多字符（字母、数字和符号的组合）】
    #     "binding_code": #绑定码，包含merchant绑定关系及角色权限与有效期等信息，如果有邀请码则在创建用户后将此用户与商户建立绑定关系
    # }
    post '/user_name' do
      # @t[:user_name].downcase!
      if PasswordRegexp.match(@t[:password])
        u = User::CustomerUser.create! @t.slice(:user_name, :password)
        bind_ret = u.bind_merchant @t[:binding_code]
        if bind_ret
          halt_err bind_ret
        else
          halt_ok data: u.down_token
        end
      else
        halt_err :password_format_err
      end
    end
    
    # 手机验证码密码注册
    # {
    #     "mobile": #手机号码
    #     "password": #密码
    #     "verify_code":"",
    #     "binding_code": #绑定码
    # }
    post '/mobile' do
      mobile_code_verify!
      if PasswordRegexp.match(@t[:password])
        u = User::CustomerUser.create! @t.slice(:mobile, :password)
        bind_ret = u.bind_merchant @t[:binding_code]
        if bind_ret
          halt_err bind_ret
        else
          halt_ok data: u.down_token
        end
      else
        halt_err :password_format_err
      end
    end
    
    # {
    #     "email": #邮箱地址
    #     "password": #密码，前端需校验两次一致
    #     "binding_code": #绑定码
    #     "login_url":#激活网址，如：https://dashboard.pooulcloud.cn/verify?verify_code=[此处填写激活码]
    # }
    post '/email' do
      # @t[:email].downcase!
      if PasswordRegexp.match(@t[:password])
        u = User::CustomerUser.create! @t.slice(:email, :password).merge(status: false)
        Job::PonyEmail.send!(email: @t[:email], verify_type: 2, verify_code: nonce_str)
        bind_ret = u.bind_merchant @t[:binding_code]
        if bind_ret
          halt_err bind_ret
        else
          halt_ok data: u.disable
        end
      else
        halt_err :password_format_err
      end
    end
    
    # ?verify_code=***
    get '/email_activate' do
      e = Job::PonyEmail.find_by!(verify_type: 2, verify_code: params[:verify_code]) rescue halt_err(:email_verify_fail)
      u = User.find_by(email: e[:email]).tap {|e| e.update! status: true}
      halt_ok data: u.enable.down_token
    end
    
  end
end
