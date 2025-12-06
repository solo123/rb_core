# Author: Jason.liu
# Contact: jminfo@126.com
#
module Ns
  module Wechat
    CONF = {
        AppID:     'wx039854f9ff682344',
        AppSecret: 'f46f0fc1ca93c73a78deeb06072472cb',
        wx_token:  'njfz',

        wx_id:     'abcd', #微信号

        access_token_url: 'https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=%s&secret=%s',
        jsapi_ticket_url: 'https://api.weixin.qq.com/cgi-bin/ticket/getticket?access_token=%s&type=jsapi',
        sign_str:         'jsapi_ticket=%s&noncestr=%s&timestamp=%s&url=%s',

        wx_download_url:  'http://file.api.weixin.qq.com/cgi-bin/media/get?access_token=%s&media_id=%s',

        token_cache:      {expires_at: Time.at(0)},
        ticket_cache:     {expires_at: Time.at(0)},

        # oauth_url: 'https://open.weixin.qq.com/connect/oauth2/authorize?appid=%s&redirect_uri=%s&response_type=code&scope=snsapi_base&state=%s#wechat_redirect',
        oauth_url: 'https://open.weixin.qq.com/connect/oauth2/authorize?appid=%s&redirect_uri=%s&response_type=code&scope=snsapi_userinfo&state=%s#wechat_redirect',
        # redirect_url: 'http://dev2.chi.tt/',
        # state: 123,

        code2openid_url: 'https://api.weixin.qq.com/sns/oauth2/access_token?appid=%{AppID}&secret=%{AppSecret}&code=%{auth_code}&grant_type=authorization_code',


        user_info_url:   'https://api.weixin.qq.com/sns/userinfo?access_token=%s&openid=%s&lang=zh_CN',

        qr_ticket_url:   'https://api.weixin.qq.com/cgi-bin/qrcode/create?access_token=%s',
        # qr_limit_code_url: 'https://api.weixin.qq.com/cgi-bin/qrcode/create?access_token=%s',
        qr_img_url:      'https://mp.weixin.qq.com/cgi-bin/showqrcode?ticket=%s',

        user_list_url:   'https://api.weixin.qq.com/cgi-bin/user/get?access_token=%s&next_openid=%s',

        wx_tmpl_msg_url: 'https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=%s'
    }

    #转化为module method
    module_function

    def cnf
      CONF
    end

    def user_list(next_id = nil)
      r = $ut.http_get(CONF[:user_list_url] % [access_token, next_id])
    end

    def qr_img_url(scene_id)
      CONF[:qr_img_url] % qr_ticket(scene_id)['ticket']
    end

    def qr_ticket(scene_id, limit: false)
      ttl = limit ? nil : 604800
      r   = $mg.cache('qr/limited/%s/scene_id/%s' % [limit, scene_id], ttl) do
        params = {action_info: {scene: {scene_id: scene_id}}}

        if limit
          params[:action_name] = 'QR_LIMIT_SCENE'
        else

          params[:action_name]    = 'QR_SCENE'
          params[:expire_seconds] = 604800
        end

        _t = $ut.http_post(CONF[:qr_ticket_url] % access_token, params: params.to_json, options: {:content_type => :json})
        _t['ticket'] ? _t : {}
      end
    end

    def oauth_url(redirect_to: CONF[:redirect_url], state: 123)
      CONF[:oauth_url] % [CONF[:app_id], $ut.url_escape(redirect_to), state]
    end

    def sign(url, timestamp: Time.current.to_i)
      noncestr = $ut.uniq_str
      {
          appId:     CONF[:app_id],
          timestamp: timestamp,
          nonceStr:  noncestr,
          signature: Digest::SHA1.hexdigest(CONF[:sign_str] % [jsapi_ticket, noncestr, timestamp, url])
      }
    end

    # def download_file(media_id)
    #   # resp = $ut.http_get_json CONF[:wx_download_url] % [access_token, media_id], json_ret: false
    #   fd = open(CONF[:wx_download_url] % [access_token, media_id])
    #   if tmp_ret
    #     file_name = __dir__ + '/../tmp/' +  (fd.headers[:content_disposition] =~ /filename="(.*?)"/ ? $1 : media_id)
    #     # str[/(?<=filename=")[^"]+/i] capture filename
    #     File.open(file_name, 'w') {|f| f.write fd}
    #     file_name
    #   else
    #     fd
    #   end
    # end

    def msg_verify_ok?(nonce, timestamp, signature)
      signature == digest_sha1([nonce, timestamp, CONF[:wx_token]].sort.join) rescue nil
    end

    def access_token
      if CONF[:token_cache][:expires_at] < Time.current - 200
        _t = $ut.http_get CONF[:access_token_url] % [CONF[:app_id], CONF[:app_secret]]
        if _t['access_token']
          _t[:expires_at]    = Time.current + _t['expires_in']
          CONF[:token_cache] = _t
        end
      end
      CONF[:token_cache]['access_token']
    end

    def jsapi_ticket
      if CONF[:ticket_cache][:expires_at] < Time.current - 200
        _t = $ut.http_get CONF[:jsapi_ticket_url] % access_token
        if _t['ticket']
          _t[:expires_at]     = Time.current + _t['expires_in']
          CONF[:ticket_cache] = _t
        end
      end
      CONF[:ticket_cache]['ticket']
    end

    def send_tmpl_msg(msg)
      t    = get_body_raw
      tmpl = 'tmpl_' + type
      t.delete('user_ids').each do |uid|
        t['to_user'] = kuser.uid2oid(uid)
        locals       = {}
        t.each { |k, v| locals[k.to_sym] = v }
        msg = erb tmpl.to_sym, locals: locals
        warn $ut.http_post($wx::CONF[:wx_tmpl_msg_url] % $wx.access_token, params: msg, options: {:content_type => :json})
      end
      js_ret_ok
    end

    def wx_user_create
      warn 'cookies[:_k_openid]>', cookies[:_k_openid]
      return if cookies[:_k_openid] && @user = _find_or_create_user_by_openid(cookies[:_k_openid])
      if @app.params[:code]
        warn 'receive code'
        url = $wx.cnf[:code2openid_url] % [$wx.cnf[:app_id], $wx.cnf[:app_secret], @app.params[:code]]
        r   = $ut.http_get url
        if r['openid']
          warn 'openid is:', r['openid']
          @user               = _find_or_create_user_by_openid(r['openid'])
          cookies[:_k_openid] = r['openid']
        end
      else
        warn 'cookies clear && redirect to <'
        cookies.clear
        @app.redirect $wx.oauth_url, '未能检测到cookie. 用户身份获取中。。。。'
      end
    end

    def _wx_ua_detect
      t   = request.env['HTTP_USER_AGENT'] || ''
      arr = []
      arr << t['MicroMessenger'] << t['iPhone'] << t['Android']
    end

    def is_wx_browser?
      _wx_ua_detect.include? 'MicroMessenger'
    end

  end
end


