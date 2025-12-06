# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Messages_SendEmail < AppBase
  
    post '/?' do
      # User.where(email: @t[:email]).exists? || halt_err(:unknown_user_email)
      # Job::PonyEmail.send!(@t.slice(:email))
      # halt_ok
      if Debug.where(title: 'login_send_email' + env['HTTP_X_REAL_IP'], expire_at: { '$gt' => Time.current }).first
        halt_err :send_high_frequency
      else
        Debug.log(title: 'login_send_email' + env['HTTP_X_REAL_IP'], expire_at: 60.seconds.after)
        Job::PonyEmail.send!(@t.slice(:email))
        halt_ok
      end
    end

    post '/email_unbind' do
      login_required!
      Job::PonyEmail.send!(email: curr_user.email)
      halt_ok
    end

    # post '/email_signout' do
    #   login_required!
    #   Job::PonyEmail.send!(email: curr_user.email)
    #   halt_ok
    # end
    
    # 查询发送短信的列表
    # ?last_id=**&page_size=***&order=***
    post '/search' do
      pooul_user_only!
      halt_ok data: page(Job::PonyEmail.where(@t))
    end
    
    post '/binding_code' do
      Job::PonyEmail.send!(email: @t[:email], verify_type: 1, verify_code: @t[:binding_code])
      halt_ok
    end
    
  end
end
