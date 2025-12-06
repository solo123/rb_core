# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Web_User_Session < AppBase

    post '/login_name' do
      u = User.where(login_name: @t[:login_name]).first
      halt_err :user_locked if u.present? && u.lock.to_i >= 5
      u = User.auth_by_password(**@t.slice(:login_name, :password))
      if u.nil?
        u = User.where(login_name: @t[:login_name]).first
        if u.present?
          u.inc(lock: 1)
          code_key = 'login_name_or_pass_err_' + u.lock.to_s
          halt_err code_key
        else
          halt_err :login_name_or_pass_err
        end
      end
      halt_err :user_disabled unless u.enabled?
      # binding_code 处理绑定关系
      bind_ret = u.bind_merchant @t[:binding_code]
      if bind_ret
        halt_err bind_ret
      else
        # 20201214 add 记录接口请求日志
        @request_log.update_user(u) if @request_log
        halt_ok data: u.down_token
      end
    end

    # {
    #     "mobile": "13800000001",
    #     "verify_code":""
    #     "binding_code": #绑定码
    # }
    post '/sms' do
      u = User::CustomerUser.where(mobile: @t[:mobile]).first
      halt_err :user_locked if u.present? && u.lock.to_i >= 5
      mobile_code_verify!
      # u = User::CustomerUser.find_or_create_by(mobile: @t[:mobile])
      if @t[:binding_code] || @t[:allow_create]
        u = User::CustomerUser.find_or_create_by(mobile: @t[:mobile])
      else
        u = User::CustomerUser.where(mobile: @t[:mobile]).first
        halt_err :condition_not_met, code: 678 if u.blank?
      end

      halt_err :user_disabled unless u.enabled?
      # binding_code 处理绑定关系
      bind_ret = u.bind_merchant @t[:binding_code]
      if bind_ret
        halt_err bind_ret
      else
        # 20201214 add 记录接口请求日志
        @request_log.update_user(u) if @request_log
        halt_ok data: u.down_token
      end
    end

    # POS机使用sn码登录
    post '/sn_code' do
      # m = Merchant.find_by('pos_info.sn_code' => @t[:sn_code], 'pos_info.device_model' => @t[:device_model])
      # u = User::CustomerUser.where(user_name: @t[:sn_code]).first_update_or_create!(password: SecureRandom.hex(3))
      # # 如果禁用了就抛错
      # halt_err :user_disabled unless u.enabled?
      # # 添加绑定关系并且更新当前商户
      # MerchantUserBinding.find_or_create_by(merchant_id: m.id, user_id: u.id)
      # u.update(curr_merchant_id: m.id)

      # halt_ok data: u.down_token.merge(private_key: m.try(:private_key))

      u = User::PosUser.where(user_name: @t[:user_name]).first
      halt_err :user_not_exist unless u.present?
      halt_err :user_disabled unless u.enabled?
      u.update(password: SecureRandom.hex(3))

      # 20201214 add 记录接口请求日志
      @request_log.update_user(u) if @request_log
      halt_ok data: u.down_token
    end

    # {
    #     "access_token":"ACCESS_TOKEN",
    #     "expires_in":7200,
    #     "refresh_token":"REFRESH_TOKEN",
    #     "openid":"OPENID",
    #     "scope":"SCOPE",
    #     "unionid":"o6_bmasdasdsad6_2sgVt7hMZOPfL"
    # }

    # wechat:
    # f二次跳转
    # https://open.weixin.qq.com/connect/oauth2/authorize?appid=APPID&redirect_uri=REDIRECT_URI&response_type=code&scope=SCOPE&state=STATE#wechat_redirect
    # ?auth_code=****
    apost '/wechat' do
      # params[:auth_type] == 'wxminipg' ? async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid]) : async_wechat_auth(params[:auth_code])
      case params[:auth_type]
      when 'wxminipg'
        openid_name = :wx_minipg_openid
        async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid])
      when 'wxgmminipg'
        openid_name = :wx_gm_minipg_openid
        async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid])
      when 'wxmp'
        openid_name = :wx_mp_openid
        async_mp_auth(params[:auth_code], params[:pm_id], params[:appid])
      else
        openid_name = :wx_web_openid
        async_wechat_auth(params[:auth_code])
      end

      @t = get_body_json!

      callback do |http|
        r = Json(http.response)
        # 根据不同的auth_type，来更新sns_account的openid字段
        r.merge!(openid_name => r[:openid])

        # 暂时认为pc登录是一定会拿到unionid的，只测了一个微信号，没有多的微信号可以测了
        # 开放平台用pc登录或者公众号的网页授权登录，应该是要授权登录的原因，所以一定有unionid
        if r[:unionid].present?
          acct = SnsAccount::Wechat.where(id: r[:unionid]).first
          # 如果这两个条件都不存在，那么就不让创建用户了
          if params[:binding_code] || (acct && acct.user) || params[:allow_create]
            acct = SnsAccount::Wechat.where(id: r[:unionid]).first_update_or_create!(r)
            if u = acct.user

              if u.lock.to_i < 5
                if u.enabled?
                  bind_ret = u.bind_merchant params[:binding_code]
                  if bind_ret
                    halt_err bind_ret
                  else
                    data = u.down_token.as_document.merge({ openid: acct.openid })
                    response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                    # 20201214 add 记录接口请求日志
                    @request_log.update_user(u) if @request_log
                    halt_ok data: data
                  end
                else
                  halt_err :user_disabled
                end
              else
                halt_err :user_locked
              end

            else
              u = User::CustomerUser.create!(wechat_binded: true)
              u.sns_accounts << acct
              # 小程序有unionid的情况下，需要解密前端传过来的数据，并更新到user
              if params[:auth_type].in?(['wxminipg', 'wxgmminipg'])
                data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
                acct.update(w_cache: {
                  nick_name: data[:nickName],
                  sex: data[:gender],
                  avatar_url: data[:avatarUrl]
                })
              end
              acct.fetch_user_info do
                bind_ret = u.bind_merchant params[:binding_code]
                if bind_ret
                  halt_err bind_ret
                else
                  data = u.down_token.as_document.merge({ openid: acct.openid })
                  response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                  # 20201214 add 记录接口请求日志
                  @request_log.update_user(u) if @request_log
                  halt_ok data: data
                end
              end
            end
          else
            halt_err :condition_not_met, code: 678
          end
        else
          # halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          # 20180925 fix: 不能直接报错，要去取unionid
          # pc暂时认为是一定有unionid的
          data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
          if data.empty?
            halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
          else
            acct = SnsAccount::Wechat.where(id: data[:unionId]).first
            # 如果这两个条件都不存在，那么就不让创建用户了
            if params[:binding_code] || (acct && acct.user) || params[:allow_create]
              acct = SnsAccount::Wechat.where(id: data[:unionId]).first_update_or_create!(r.merge(unionid: data[:unionId], w_cache: {
                  nick_name: data[:nickName],
                  sex: data[:gender],
                  avatar_url: data[:avatarUrl]
                }))
              if u = acct.user

                if u.lock.to_i < 5
                  if u.enabled?
                    bind_ret = u.bind_merchant params[:binding_code]
                    if bind_ret
                      halt_err bind_ret
                    else
                      data = u.down_token.as_document.merge({ openid: acct.openid })
                      response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                      # 20201214 add 记录接口请求日志
                      @request_log.update_user(u) if @request_log
                      halt_ok data: data
                    end
                  else
                    halt_err :user_disabled
                  end
                else
                  halt_err :user_locked
                end

              else
                u = User::CustomerUser.create!(wechat_binded: true)
                u.sns_accounts << acct
                acct.fetch_user_info do
                  bind_ret = u.bind_merchant params[:binding_code]
                  if bind_ret
                    halt_err bind_ret
                  else
                    data = u.down_token.as_document.merge({ openid: acct.openid })
                    response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                    # 20201214 add 记录接口请求日志
                    @request_log.update_user(u) if @request_log
                    halt_ok data: data
                  end
                end
              end
            else
              halt_err :condition_not_met, code: 678
            end
          end
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    apost '/alipay' do
      async_alipay_mp_auth(params[:auth_code])
      callback do |http|
        doc = Json(http.response)
        sign_result, r = AlipaySignTools.verify(doc)
        if sign_result
          r.merge!(openid: r.delete(:user_id))
          acct = SnsAccount::Alipay.where(id: r[:openid]).first_update_or_create!(r)
          if u = acct.user

            if u.lock.to_i < 5
              if u.enabled?
                bind_ret = u.bind_merchant params[:binding_code]
                if bind_ret
                  halt_err bind_ret
                else
                  data = u.down_token.as_document.merge({ openid: acct.openid })
                  response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                  # 20201214 add 记录接口请求日志
                  @request_log.update_user(u) if @request_log
                  halt_ok data: data
                end
              else
                halt_err :user_disabled
              end
            else
              halt_err :user_locked
            end

          else
            u = User::CustomerUser.create!(alipay_binded: true)
            u.sns_accounts << acct

            acct.fetch_user_info do
              bind_ret = u.bind_merchant params[:binding_code]
              if bind_ret
                halt_err bind_ret
              else
                data = u.down_token.as_document.merge({ openid: acct.openid })
                response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                # 20201214 add 记录接口请求日志
                @request_log.update_user(u) if @request_log
                halt_ok data: data
              end
            end
          end
        else
          halt_err :verify_sign_err
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

    apost '/alipay_gm_mini' do
      async_alipay_minipg_auth(params[:auth_code])
      callback do |http|
        r = Json(http.response)
        if r[:error_response]
          halt_err msg: r[:error_response][:msg] + ',' + r[:error_response][:sub_msg]
        else
          r = r[:alipay_system_oauth_token_response]
          r.merge!(openid: r.delete(:user_id))
          acct = SnsAccount::Alipay.where(id: r[:openid]).first_update_or_create!(r)
          if u = acct.user

            if u.lock.to_i < 5
              if u.enabled?
                bind_ret = u.bind_merchant params[:binding_code]
                if bind_ret
                  halt_err bind_ret
                else
                  data = u.down_token.as_document.merge({ openid: acct.openid })
                  response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
                  # 20201214 add 记录接口请求日志
                  @request_log.update_user(u) if @request_log
                  halt_ok data: data
                end
              else
                halt_err :user_disabled
              end
            else
              halt_err :user_locked
            end

          else
            u = User::CustomerUser.create!(alipay_binded: true)
            u.sns_accounts << acct

            bind_ret = u.bind_merchant params[:binding_code]
            if bind_ret
              halt_err bind_ret
            else
              data = u.down_token.as_document.merge({ openid: acct.openid })
              response.headers[MyEnv.config[:login_token_name]] = u.tmp_token.id
              # 20201214 add 记录接口请求日志
              @request_log.update_user(u) if @request_log
              halt_ok data: data
            end
          end
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

    delete '/?' do
      login_required!
      curr_user.logout
      halt_ok
    end

  end
end
