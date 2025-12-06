#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
require_relative 'page_helpers'
require_relative 'wechat_helpers'
require_relative 'alipay_helpers'
module Ns
  module BaseHelpers
    extend ActiveSupport::Concern
    include AppHelpers, PageHelpers, WechatHelpers, AlipayHelpers#, Sinatra::Cookies

    def get_header(name)
      key = "http_#{name.gsub('-', '_')}".upcase
      request.env[key]
    end

    def set_monitor_paths(*paths)
      monitor_paths.concat paths
    end

    def monitor_paths
      @js_app[:monitor_paths] ||= []
    end

    def jwt?
      @js_app[:jwt]
    end

    def get_body_raw
      @js_app.key?(:raw_body) ? @js_app[:raw_body] : (@js_app[:raw_body] = request.body.read.presence)
    end

    def get_body_auto!
      get_body_raw&.auto_parsed!
    end

    def get_body_query!
      # env['rack.request.query_hash']
      get_body_raw.try { |s| Hash.from_qstr(s) }
    end

    def get_body_json!
      get_body_raw.try { |s| Json(s) } || {}
    rescue
      Debug.log title: 'json_parse_error', url: env['REQUEST_URI'], raw_body: get_body_raw
      raise
    end

    def get_body_xml!
      get_body_raw.try { |s| Hash.from_simple_xml(s) }
    end

    def err_raised?
      env['sinatra.error'].present?
    end

    def halt_ok(code_key = 'success', **opt)
      # 20200927 add 登录接口被人爆破，需要做ip限制，成功后解除
      if env['REQUEST_URI']['/web/user/session/login_name']
        ip = env['HTTP_X_REAL_IP']
        Debug.where(title: 'ip_limit_log', ip: ip, created_at: (30.minutes.ago..Time.current)).destroy_all
      end
      halt_json code_key, opt
    end

    def halt_err(code_key = 'error', **opt)
      # 20200927 add 登录接口被人爆破，需要做ip限制
      if env['REQUEST_URI']['/web/user/session/login_name']
        ip = env['HTTP_X_REAL_IP']
        Debug.log(title: 'ip_limit_log', ip: ip, msg: code_key)
      end
      halt_json code_key, opt
    end

    def halt_json(code_key, opt)
      r = ErrMsg.get(code_key).merge!(opt)
      # err_raised
      if (e = env['sinatra.error']).present?
        trace = {
            platform:      _detect_ua,
            ua:            env['HTTP_USER_AGENT'],
            ip:            request.ip,
            req_time:      Time.current.to_s,
            sinatra_route: env['sinatra.route'],
            url:           "#{request.request_method} #{request.url}",
            raw_body:      get_body_raw,
            posted_json:   @t,
            Exception:     e.class.name + ',' + e.message,
            ex_extra:      e.try(:ex_extra),
            tline:         e.backtrace.first(20).reverse,
        }

        r[:debug_id] = ErrLog.create(r.merge(trace: trace)).id
      end

      if MyEnv.debug_allowed?
        (r[:debug] ||= {}).merge!(
            curr_user: curr_user_info,
            curr_env: MyEnv.curr_env,
            database_name: MyEnv.database_name,
            async: @async_running
        )
        if e.present? #error_raised?
          r[:debug].merge!(
              Exception: "#{e.message} (#{e.class.name})",
              ex_extra: e.try(:ex_extra)
          )
        end
        r.time_elapsed!(self)  #只有开发环境，才送时间消耗。
      else
        r.delete(:debug)
      end

      # set_monitor_paths '/pay'
      # MonitorRequest.log(self, resp)
      cancel_all_cb
      # cors_negotiation_process


      fmt = r.extract!(:jwt, :nojwt, :inside)
      body_s = if fmt[:jwt] && !fmt[:nojwt]
                 content_type :txt
                 r.to_pooul_jwt
                 # JSON::JWT.new(r.merge nonce_str: nonce_str).sign(POOUL_PRIVATE_KEY, :RS256).to_s
               elsif fmt[:inside]
                 content_type :txt
                 r.to_pooul_jwt
               else
                 fmt[:jwt] && r.delete(:debug)
                 content_type :json
                 r.to_json
               end
      # 20201214 add 记录接口请求日志
      @request_log.update!({ response_body: r.to_json }.time_elapsed!(@request_log)) if @request_log

      act = @async_running ? :ahalt : :halt
      self.send act, 200, body_s #ActiveSupport to_json
    end

  end
end
