#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module WechatHelpers
    extend ActiveSupport::Concern

    # 获取不同的openid对应的key
    def get_openid_name
      case params[:auth_type]
      when 'member_wxminipg'
        :member_wx_minipg_openid
      when 'wxminipg'
        :wx_minipg_openid
      when 'wxmp'
        :wx_mp_openid
      else
        :wx_web_openid
      end
    end

    # 不同的登录方式
    def async_auth
      case params[:auth_type]
      when 'member_wxminipg', 'wxminipg'
        async_minipg_auth(params[:auth_code], params[:pm_id], params[:appid])
      when 'wxmp'
        async_mp_auth(params[:auth_code], params[:pm_id], params[:appid])
      else
        async_wechat_auth(params[:auth_code])
      end
    end

    # f二次跳转
    # https://open.weixin.qq.com/connect/oauth2/authorize?appid=APPID&redirect_uri=REDIRECT_URI&response_type=code&scope=SCOPE&state=STATE#wechat_redirect

    # #测试
    # AppID     = 'wx039854f9ff682344'
    # AppSecret = 'f46f0fc1ca93c73a78deeb06072472cb'
    #
    # #正式
    # AppID     = 'wx48949174843207fd'
    # AppSecret = '740ba2c7c874d0ecb456a1d0b93e68c3'

    # 网页登录
    CODE2OPENID_URL = 'https://api.weixin.qq.com/sns/oauth2/access_token?appid=%{appid}&secret=%{secret}&code=%{auth_code}&grant_type=authorization_code'
    def async_wechat_auth(auth_code)
      config = { auth_code: auth_code }
      app_config = AppConfig.get_config(params[:subject], 3)
      app_config = { appid: MyEnv[:wechat][:AppID], secret: MyEnv[:wechat][:AppSecret] } unless app_config
      config.merge!(app_config)
      url = format(CODE2OPENID_URL, config)
      AsyncHttp.get(url).notify(self)
    end

    # 小程序登录
    Code2SessionUrl = 'https://api.weixin.qq.com/sns/jscode2session?appid=%{appid}&secret=%{secret}&js_code=%{auth_code}&grant_type=authorization_code'
    def async_minipg_auth(auth_code, pm_id = nil, appid = nil)
      config = { auth_code: auth_code }
      if appid.present?
        app_config = { appid: appid, secret: MyEnv[:other_minipgs][appid][:secret] }
      elsif pm_id.present?
        mc = MerchantConfig.where(merchant_id: pm_id).first
        app_config = { appid: mc[:mini_appid], secret: mc[:mini_secret] }.compact_blank
      else
        app_config = AppConfig.get_config(params[:subject], 1)
      end
      app_config = { appid: MyEnv[:minipg][:AppID], secret: MyEnv[:minipg][:AppSecret] } unless app_config
      config.merge!(app_config)
      url = format(Code2SessionUrl, config)
      AsyncHttp.get(url).notify(self)
    end

    # wx26a0ffd6bfa99df7
    # e1ce63028aa86c8bea7992cadf72608d
    # 这里测试和生产都是固定的
    # 公众号登录
    def async_mp_auth(auth_code, pm_id = nil, appid = nil)
      config = { auth_code: auth_code }
      if appid.present?
        app_config = { appid: appid, secret: MyEnv[:other_minipgs][appid][:secret] }
      elsif pm_id.present?
        mc = MerchantConfig.where(merchant_id: pm_id).first
        app_config = { appid: mc[:mp_appid], secret: mc[:mp_secret] }.compact_blank
      else
        app_config = AppConfig.get_config(params[:subject], 2)
      end
      app_config = { appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d' } unless app_config
      config.merge!(app_config)
      url = format(CODE2OPENID_URL, config)
      AsyncHttp.get(url).notify(self)
    end

    # 获取公众号access_token
    ACCESS_TOKEN_URL = 'https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=%{appid}&secret=%{secret}'
    def mp_token
      app_config = AppConfig.get_config(params[:subject], 2)
      app_config = { appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d' } unless app_config
      url = format(ACCESS_TOKEN_URL, app_config)
      AsyncHttp.get(url).notify(self)
    end

    # 获取小程序access_token
    def mini_token pm_id = nil
      if pm_id.present?
        mc = MerchantConfig.where(merchant_id: pm_id).first
        app_config = { appid: mc[:mini_appid], secret: mc[:mini_secret] }.compact_blank
      else
        app_config = AppConfig.get_config(params[:subject], 1)
      end
      app_config = { appid: MyEnv[:minipg][:AppID], secret: MyEnv[:minipg][:AppSecret] } unless app_config
      url = format(ACCESS_TOKEN_URL, app_config)
      AsyncHttp.get(url).notify(self)
    end

    # 微信企业打款认证
    COMPANY_PAYMENT_URL = 'https://api.mch.weixin.qq.com/mmpaymkttransfers/promotion/transfers'
    SP_KEY = '6Uc2ACa4EpRuZe86fetUsPEcuspUWUcr'
    BK_KEY = 'pcdDWhZ28aqxT2T4gRcYiBA6EsQhgN14'
    def company_payment param
      use_back = params[:appid].present? && params[:appid] != 'wx26a0ffd6bfa99df7'
      doc = {
        mch_appid: use_back ? params[:appid] : 'wx26a0ffd6bfa99df7',
        mchid: use_back ? '1579635431' : '1322054701',
        nonce_str: nonce_str,
        partner_trade_no: param[:partner_trade_no],
        openid: param[:openid],
        check_name: 'FORCE_CHECK',
        re_user_name: param[:real_name],
        amount: param[:amount],
        desc: '认证',
        spbill_create_ip: '192.168.0.1'
      }
      key = use_back ? BK_KEY : SP_KEY
      doc[:sign] = digest_md5(doc.to_signing_str + "&key=#{key}")
      conn_opts = {
        ssl: {
          private_key_file: 'cert2/wechat/' + (use_back ? '1579635431_key.pem' : 'apiclient_key.pem'),
          cert_chain_file:  'cert2/wechat/' + (use_back ? '1579635431_cert.pem' : 'apiclient_cert.pem'),
          verify_peer:      false
        }
      }
      AsyncHttp.xml_post(COMPANY_PAYMENT_URL, body: doc, conn_opts: conn_opts).notify(self)
    end

    # 解密小程序登录时传送过来的encrypted_data
    def encrypt_minipg session_key, iv, encrypted_data
      data = {}
      begin
        aes_key = Base64.decode64(session_key)
        aes_iv = Base64.decode64(iv)
        encrypted = Base64.decode64(encrypted_data)

        cipher = OpenSSL::Cipher.new('AES-128-CBC')
        cipher.decrypt
        cipher.padding = 0
        cipher.key = aes_key
        cipher.iv  = aes_iv
        result = cipher.update(encrypted) + cipher.final
        # result 后面有怪异字符要去掉
        d = result.split('}}')[0] + '}}'
        data = Json(d)
      rescue Exception => e
        puts e.message
        data = {}
      end
      data
    end

    #--获取小程序码：
    #
    CONF = {

      # {
      #     "access_token": "FpIZJp1iUhBafYKauBCKEZ5JQBmQOZ7_j9C12TTVJ5oXtICg5QOMEWizr07gscr5gRNpy9z_l1f9c-XScC1RUxvOQx_8Np_S7YFEVdcvaaMJZYhABATJI",
      #     "expires_in": 7200
      # }
      access_token_url: 'https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=%s&secret=%s',
      # {"path": "pages/index?query=1&abc=123", "width": 430, "scene": "a_b_c_d"}
      wxa_code_url: 'https://api.weixin.qq.com/cgi-bin/wxaapp/createwxaqrcode?access_token=%s',
    }

    def msg_verify_ok?(nonce, timestamp, signature)
      signature == Digest::SHA1.hexdigest([nonce, timestamp, WxaToken].sort.join) rescue nil
    end

    def wxa_access_token
      h = MgCache.fetch('%s/wxa_access_token' % MyEnv.curr_env, ttl: 1.5.hours) do
        t = Json HTTParty.get(CONF[:access_token_url] % [MyEnv[:minipg][:AppID], MyEnv[:wechat][:AppSecret]]).body
        t[:access_token].present? ? t : nil
      end
      h && h[:access_token]
    end

    # body = {"path": "pages/index?query=1", "width": 430}
    def make_wxa_code_pic(body)
      s = digest_md5(body.to_json)
      download_url = "/wxa_pics/#{s}.jpg"
      fname = 'public' + download_url
      unless File.exists?(fname)
        wx_url = CONF[:wxa_code_url] % wxa_access_token
        res = HTTParty.post wx_url, body: body.to_json, headers: {'Content-Type' => 'application/json; charset=utf-8'}
        if res.success?
          File.write(fname, res.body)
        else
          app_raise 'wxa_pic_request_error'
        end
      end

      MyEnv.https_prefix + download_url
    end

    def v3_sign method, url, body
      url_parse = URI.parse(url)
      nonceStr = SecureRandom.hex(6)
      timestamp = Time.current.to_i.to_s
      canonical_url = url_parse.path + (url_parse.query.present? ? ('?' + url_parse.query) : '')
      message = method + "\n" + canonical_url + "\n" + timestamp + "\n" + nonceStr + "\n" + body + "\n"
      k = OpenSSL::PKey::RSA.new(File.read('cert2/wechat/apiclient_key.pem'))
      signature = Base64.strict_encode64(k.sign(OpenSSL::Digest::SHA256.new, message))
      data = {
        mchid: '1322054701',
        nonce_str: nonceStr,
        signature: signature,
        timestamp: timestamp,
        serial_no: '33E1C726ADFF05E22D72675BCE032B99F68F4EF1',
      }
      puts 'WECHATPAY2-SHA256-RSA2048 ' + data.to_a.map{ |d| d[0].to_s + '="' + d[1].to_s + '"' }.join(',')
      'WECHATPAY2-SHA256-RSA2048 ' + data.to_a.map{ |d| d[0].to_s + '="' + d[1].to_s + '"' }.join(',')
    end

    def v3_headers method, url, body
      {
        'Content-Type' => 'application/json',
        'Accept' => 'application/json',
        'User-Agent' => '用户代理(https://zh.wikipedia.org/wiki/User_agent)',
        'Authorization' => v3_sign(method, url, body),
      }
    end

    def v3_decrypt str
      k = OpenSSL::PKey::RSA.new(File.read('cert2/wechat/apiclient_key.pem'))
      k.private_decrypt(Base64.decode64(str), OpenSSL::PKey::RSA::PKCS1_OAEP_PADDING)
    end

  end
end


__END__

测试环境：
AppID(小程序ID) ：wx79f3783ab5cd5d05
AppSecret(小程序密钥)：604c0545c7430baf11d6398d35ea94c1

生产环境：
AppID(小程序ID) ：wxaddb65bc55bd41de
AppSecret(小程序密钥) ：97eea42adce3203c9ea29ee9a811d619
