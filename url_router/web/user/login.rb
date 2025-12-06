# frozen_string_literal: true

module Ns
  class Url_Web_User_Login < AppBase

    # 新的微信登录
    apost '/wechat' do
      @t = get_body_json!
      async_auth
      callback do |http|
        r = Json(http.response)
        # 根据不同的auth_type，来更新sns_account的openid字段
        r.merge!(get_openid_name => r[:openid])
        # 暂时认为pc登录是一定会拿到unionid的，只测了一个微信号，没有多的微信号可以测了
        # 开放平台用pc登录或者公众号的网页授权登录，应该是要授权登录的原因，所以一定有unionid
        unionid = r[:unionid]
        # 没有unionid不能直接报错，可以去取
        if unionid.empty?
          data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
          acct.update(w_cache: { nick_name: data[:nickName], sex: data[:gender], avatar_url: data[:avatarUrl] }.compact_blank)
          unionid = data[:unionId]
        end
        # 如果最后还没有获取到unionid，报错
        if unionid.empty?
          halt_err :without_unionid, debug: r.merge(title: 'wechat authcode callback')
        else
          # 如果sns不存在，就创建
          acct = SnsAccount::Wechat.where(id: r[:unionid]).first_update_or_create!(r)
          acct.fetch_user_info # 找到acct就可以更新昵称头像等信息，因为后面不会再添加user
          if user = acct.user
            if user.enabled?
              data = user.down_token.as_document.merge({ openid: acct.openid })
              response.headers[MyEnv.config[:login_token_name]] = user.tmp_token.id
              halt_ok data: data
            else
              halt_err :user_disabled
            end
          else
            halt_ok data: { unionid: acct.id, openid: acct.openid }
          end
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # 获取微信手机号，只有小程序可以拿
    apost '/wechat_mobile' do
      @t = get_body_json!
      async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid])
      callback do |http|
        r = Json(http.response)
        data = encrypt_minipg(r[:session_key], @t[:iv], @t[:encrypted_data])
        # 如果没有unionid，或者是没有对应的sns，报错
        acct = SnsAccount::Wechat.find(@t[:unionid])
        acct.update(w_cache: { nick_name: data[:nickName], sex: data[:gender], avatar_url: data[:avatarUrl] }.compact_blank)
        if acct.user
          # 到这一步的都是sns没有对应user的，如果有就报错
          halt_err :already_exist_user
        else
          user = User::CustomerUser.find_or_create_by(mobile: data[:phoneNumber])
          user.sns_accounts << acct
          user.update(wechat_binded: true)
          acct.fetch_user_info # 添加完user才更新头像昵称等信息
          # 返回登录状态
          data = user.down_token.as_document.merge({ openid: acct.openid })
          response.headers[MyEnv.config[:login_token_name]] = user.tmp_token.id
          halt_ok data: data
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end

    end

  end
end
