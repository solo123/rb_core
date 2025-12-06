# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Messages_SendSms < AppBase
    
    # {
    #     "verify_type": #发送模版类型，0 注册及找回密码验证码，1 用户绑定商户链接，2. 用户绑定手机
    #     "mobile": #接收手机号，手机号码合法性校验，连续对同一个手机号码60秒内只允许发一次
    # }
    
    post '/?' do
      # User.where(mobile: @t[:mobile]).exists? || halt_err(:unknown_user_mobile)
      if Debug.where(title: 'login_send_sms' + env['HTTP_X_REAL_IP'], expire_at: { '$gt' => Time.current }).first
        halt_err :send_high_frequency
      else
        Debug.log(title: 'login_send_sms' + env['HTTP_X_REAL_IP'], expire_at: 60.seconds.after)
        Job::AliSms.send!(@t.slice(:mobile, :subject))
        halt_ok
      end
    end
    
    post '/mobile_unbind' do
      login_required!
      Job::AliSms.send!(@t.slice(:subject).merge({ mobile: curr_user.mobile }))
      halt_ok
    end

    # post '/mobile_signout' do
    #   login_required!
    #   Job::AliSms.send!(mobile: curr_user.mobile)
    #   halt_ok
    # end
    
    # 查询发送短信的列表
    # ?last_id=**&page_size=***&order=***
    post '/search' do
      pooul_user_only!
      halt_ok data: page(Job::AliSms.where(@t))
    end
    
    
    # {
    #     mobile:
    #     binding_code:
    # }
    post '/binding_code' do
      Job::AliSms.send!(mobile: @t[:mobile], verify_type: 1, verify_code: @t[:binding_code])
      halt_ok
    end
  
  end
end
