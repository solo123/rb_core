# frozen_string_literal: true

module Ns
  class RequestLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:RequestLog) }

    field :platform_merchant_id, type: String
    field :merchant_id, type: String
    field :user_id, type: Integer
    field :scene, type: String

    index user_id: 1
    index({ request_at: 1, platform_merchant_id: 1, merchant_id: 1 })
    index({ request_at: 1 }, expire_after_seconds: 30.days) # auto expirecy

    # {
    #   "REQUEST_METHOD"=>"GET",
    #   "REQUEST_PATH"=>"/cms/pooul_bills/today",
    #   "PATH_INFO"=>"/today",
    #   "QUERY_STRING"=>"merchant_id=5599117485174526&desc=2",
    #   "REQUEST_URI"=>"/cms/pooul_bills/today?merchant_id=5599117485174526&desc=2",
    #   "SERVER_PROTOCOL"=>"HTTP/1.1",
    #   "HTTP_VERSION"=>"HTTP/1.1",
    #   "HTTP_HOST"=>"api-ruby.staging.pooul.com",
    #   "HTTP_USER_AGENT"=>"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/87.0.4280.88 Safari/537.36",
    #   "HTTP_ACCEPT"=>"application/json, text/plain, */*",
    #   "HTTP_ACCEPT_ENCODING"=>"gzip, deflate, br",
    #   "HTTP_ACCEPT_LANGUAGE"=>"zh-CN,zh;q=0.9,zh-TW;q=0.8,en-US;q=0.7,en;q=0.6",
    #   "HTTP_AUTHORIZATION"=>"f98cee255fc7dd86a3a36f4373545aa52328e52a",
    #   "HTTP_FORWARDED"=>"proto=http;host=api-dev.pooul.com;for=\"10.0.1.17:57140\"",
    #   "HTTP_ORIGIN"=>"https://mm.pooulcloud.cn",
    #   "HTTP_REFERER"=>"https://mm.pooulcloud.cn/",
    #   "HTTP_SEC_FETCH_DEST"=>"empty",
    #   "HTTP_SEC_FETCH_MODE"=>"cors",
    #   "HTTP_SEC_FETCH_SITE"=>"cross-site",
    #   "HTTP_X_FORWARDED_FOR"=>"10.0.0.2",
    #   "HTTP_X_FORWARDED_HOST"=>"api-ruby.staging.pooul.com",
    #   "HTTP_X_FORWARDED_PORT"=>"443",
    #   "HTTP_X_FORWARDED_PROTO"=>"https",
    #   "HTTP_X_FORWARDED_SERVER"=>"18b8036055fb",
    #   "HTTP_X_REAL_IP"=>"10.0.0.2",
    #   "rack.url_scheme"=>"https",
    #   "SERVER_NAME"=>"api-ruby.staging.pooul.com",
    #   "SERVER_PORT"=>"443",
    #   "rack.input"=>#<StringIO:0x000055e405cc1368>,
    #   "REMOTE_ADDR"=>"10.0.1.17",
    #   "async.callback"=>#<Method: #<Rainbows::EventMachine::Client:0x000055e409cc5f18 @signature=219, @_io=#<Rainbows::Client:fd 47>, @deferred=nil, @hp=#<Rainbows::HttpParser:0x000055e409cc5e50 @keepalive_requests=348, @hijack_io=#<Rainbows::Client:fd 47>>, @env={...}, @buf="", @state=:body, @input=#<StringIO:0x000055e40c612858>, @buf2="{\"read_status\":false}">.write_async_response>, "async.close"=>#<EventMachine::DefaultDeferrable:0x000055e40c1606e8>,
    #   "rack.hijack"=>#<Rainbows::HttpParser:0x000055e409cc5e50 @keepalive_requests=348, @hijack_io=#<Rainbows::Client:fd 47>>,
    #   "rack.errors"=>#<File:/app/log/error.rainbows.log>,
    #   "rack.multiprocess"=>true,
    #   "rack.multithread"=>false,
    #   "rack.run_once"=>false,
    #   "rack.version"=>[1, 2],
    #   "rack.hijack?"=>true,
    #   "SCRIPT_NAME"=>"/cms/pooul_bills",
    #   "SERVER_SOFTWARE"=>"Rainbows! 5.1.1",
    #   "rack.logger"=>#<Rack::NullLogger:0x000055e40a516460 @app=#<Ns::Url_Cms_PooulBills:0x000055e40a516780 @default_layout=:layout, @preferred_extension=nil, @app=nil, @template_cache=#<Tilt::Cache:0x000055e40a516758 @cache={}>>>,
    #   "rainbows.model"=>:EventMachine,
    #   "rainbows.autochunk"=>true,
    #   "raven.requested_at"=>2020-12-10 15:09:24 +0800,
    #   "rack.request.query_string"=>"merchant_id=5599117485174526&desc=2",
    #   "rack.request.query_hash"=>{"merchant_id"=>"5599117485174526", "desc"=>"2"},
    #   "sinatra.route"=>"GET /today"
    # }
    def self.log env, t, curr_user
      pm_id = curr_user&.curr_merchant.present? ? (curr_user.curr_merchant.platform_merchant? ? curr_user.curr_merchant_id : curr_user.curr_merchant[:platform_merchant_id]) : nil
      self.create!({
        request_at: Time.current,
        user_id: curr_user&.id,
        merchant_id: curr_user&.curr_merchant_id,
        platform_merchant_id: pm_id,
        scene: env['HTTP_SCENE'],
        request_method: env['REQUEST_METHOD'],
        request_path: env['REQUEST_PATH'],
        referer: env['HTTP_REFERER'],
        ip: env['HTTP_X_REAL_IP'],
        user_agent: env['HTTP_USER_AGENT'],
        query_string: env['QUERY_STRING'],
        request_body: t.to_json,
      })
    end

    def update_user curr_user
      pm_id = curr_user&.curr_merchant.present? ? (curr_user.curr_merchant.platform_merchant? ? curr_user.curr_merchant_id : curr_user.curr_merchant[:platform_merchant_id]) : nil
      update!({
        user_id: curr_user&.id,
        merchant_id: curr_user&.curr_merchant_id,
        platform_merchant_id: pm_id,
      }.time_elapsed!(self))
    end

  end
end

