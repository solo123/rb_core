#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class AppBase < Sinatra::Base
    include BaseHelpers
    include EM::Deferrable
    register Sinatra::Async #, Sinatra::ConfigFile

    # ancestors order
    # Ns::Url_Debug,
    # Ns::AppBase,
    # Sinatra::Async::Helpers,
    # EventMachine::Deferrable,
    # Ns::BaseHelpers,
    # Ns::AppHelpers,
    # Ns::PageHelpers,
    # Ns::WechatHelpers,
    # Sinatra::Base,
    # Sinatra::Templates,
    # Sinatra::Helpers,
    # Rack::Utils,

    configure do
      enable :dump_errors #, :method_override #, :logging#, :raise_errors, :show_exceptions, :threaded
      disable *%i(protection method_override logging run static show_exceptions raise_errors reload sessions threaded) #, :reload_templates
      # set :show_exceptions => :after_handler
      # set default_encoding: 'utf-8'
      add_charset << 'application/json'
      # set login_token_ttl: 360.minutes

      # domain, path, secure, httponly, max_age, expires
      # set cookie_ttl: 10.days #used in User.cookie_expired? User.cookie_need_refreshed?
      # set cookie_options: {
      #     path: '/',
      #     domain: '.pooulcloud.cn',
      #     max_age:  cookie_ttl,
      #     secure: false,
      #     httponly: false
      # }
    end

    SKIP_PREFIX = %w[/v2/ /sys/ /web/inside/]
    before do
      self.time_marked!
      @js_app = {}
      MyEnv.setup(self)
      cache_control :no_cache

      # 先注释掉，slb模式下HTTP_X_REAL_IP要改
      # halt_err :ip_black_limit if IpBlack.where(ip: env['HTTP_X_REAL_IP']).first

      ip_limit_count = SysConfig.first[:ip_limit_count]
      if ip_limit_count.present? && env['REQUEST_URI']['/cms']
        ip_limit = IpLimit.where(ip: env['HTTP_X_REAL_IP'], minute_at: Time.current.strftime('%F %H:%M')).find_one_and_update({:$inc => {count: 1}, :$set => {expire_at: 30.minutes.after}}, :upsert => true, :return_document => :after)
        halt_err :whole_ip_limit if ip_limit.count > ip_limit_count
      end

      next if SKIP_PREFIX.any? { |pre| env['REQUEST_URI'].start_with?(pre) } # request.url

      if env['REQUEST_URI']['/web/notifies/cmbc'] || env['REQUEST_URI']['/web/notifies/cmbc_file'] || env['REQUEST_URI']['/web/notifies/zt_sign_cb'] || env['REQUEST_URI']['/web/notifies/ztfzdf_bind_cb'] || env['REQUEST_URI']['/front_jumps'] || env['REQUEST_URI']['/web/notifies/zxzb'] || env['REQUEST_URI']['/web/notifies/snb'] || env['REQUEST_URI']['/web/notifies/skt']
        @t = get_body_query!
      elsif env['CONTENT_TYPE'].to_s.start_with?('multipart/form-data')
        @t = env['rack.request.form_hash'].symbolize_keys
      else
        @t = get_body_json!
      end
      # only calc once
      self.curr_user = MyEnv.debug_allowed? && params[:login_as].present? ? User.login_as(params[:login_as]) : User.from_login_token
      # 20201214 add 记录接口请求日志
      if (env['REQUEST_URI']['/cms'] || env['REQUEST_URI']['/web/user/session']) && !env['REQUEST_URI']['/cms/request_logs']
        @request_log = RequestLog.log(env, @t, curr_user)
        @request_log.time_marked!
      end
    end

    after do
      # 20201214 add 记录接口请求日志
      if @request_log && !@request_log[:status]
        doc = { status: 200 }
        @request_log.update!(doc.time_elapsed!(@request_log))
      end
    end

    not_found do
      # 20201214 add 记录接口请求日志
      if @request_log
        doc = { status: 404 }
        @request_log.update!(doc.time_elapsed!(@request_log))
      end
      halt 404, 'szpl: url_not_found!'
    end

    error do
      e = env['sinatra.error']
      # 20201214 add 记录接口请求日志
      if @request_log
        doc = { status: 500 } + ex_debug_info(e)
        @request_log.update!(doc.time_elapsed!(@request_log))
      end

      err_msg_id = case e
         when Mongoid::Errors::Validations
           e.summary.split(':', 2).last
         when JSON::JWS::VerificationFailed
           'jwt_verify_err'
         when MultiJson::ParseError
           'json_parse_err'
         when Mongoid::Errors::DocumentNotFound
           'mongo_id_not_found'
         when Mongo::Error::OperationFailure
           e.message['duplicate'] ? e.message.split(':')[2].strip : e.class.name
         when AppErr
           e.message
         else
           e.class.name
           # format('captured: [%s] error: %s', e.class.name, e.message)
         end
      halt_err err_msg_id
    end
  end #end class
end
