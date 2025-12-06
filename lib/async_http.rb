#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module AsyncHttp
    CONN_OPTS = {
      # :connect_timeout    => 10, # default connection setup timeout
      # :inactivity_timeout => 10, # default connection inactivity (post-setup) timeout

      # :ssl => {
      #   :private_key_file => '/tmp/server.key',
      #   :cert_chain_file  => '/tmp/server.crt',
      #   :verify_peer      => false
      # },

      # :bind => {
      #   :host => '123.123.123.123', # use a specific interface for outbound request
      #   :port => '123'
      # },

      # :proxy => {
      #   :host          => '127.0.0.1', # proxy address
      #   :port          => 9000, # proxy port
      #   # :type          => :socks5, # default proxy mode is HTTP proxy, change to :socks5 if required
      #   # :authorization => ['user', 'pass'] # proxy authorization header
      # }
    }

    REQ_OPTS = {
      # :redirects => 0, # follow 3XX redirects up to depth 5
      # :keepalive => true, # enable keep-alive (don't send Connection:close header)
      # :head      => {
      # 'user-agent' => 'curl/7.30.0',
      # 'authorization'   => ['user', 'pass'], # basic auth will be automatically encoded
      # 'x-header'        => 'string', # list of request headers
      # "accept-encoding" => "gzip, compressed"  #默认值
      # http.response_header["CONTENT_ENCODING"] # => "gzip"
      # http.response # => uncompressed data
      # },
      # :path      => '/string', # request path (will override one in host)
      # :query     => 'key=val' || {}, # query string, can be passed as string or as a ruby hash
      # :body      => 'string' || {}, # string, or ruby hash (which will be form encoded)
      # :file      => 'path/to/file', # stream data off disk through EM's fast file stream
    }
    module_function
    %i(get put post delete xml_post form_post json_post).each do |symbl|
      define_method symbl, ->(url, opts = {}) { _request(symbl, url, opts) }
    end

    def _request(method, url, opts = {})
      # if method.in?(%i(post put)) && opts[:body].is_a?(Hash)
      #   (opts[:head] ||= {})['content-type'] = 'application/x-www-form-urlencoded; charset=utf-8'
      # end

      case method
      when :xml_post
        opts[:body].present? and opts[:body] = opts[:body].to_simple_xml
        (opts[:head] ||= {}).merge! HttpXmlHeader

      when :form_post
        (opts[:head] ||= {}).merge! HttpFormHeader

      when :json_post
        opts[:body].present? and opts[:body] = opts[:body].to_json
        (opts[:head] ||= {}).merge! HttpJsonHeader
      end

      if method['_post']
        method = :post
      end

      conn_opts = opts.delete(:conn_opts) || {}
      http = EM::HttpRequest.new(url, CONN_OPTS.merge(conn_opts)).send(method, **REQ_OPTS, **opts)
      http.callback do
        if http.resp_ok? # && rc == '00'
          http.receivers.succeed http
        else
          http.receivers.fail req_debug_info(http).slice(:http_debug_id)
        end
      end

      http.errback do
        http.receivers.fail req_debug_info(http).slice(:http_debug_id)
      end
      # http.timeout(10, http)
    end

  end
end
