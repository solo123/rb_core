#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class EmHttpDebug
    def request(http, head, body)
      # head['user-agent'] = 'Mozilla/5.0 (Windows NT 10.0; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/41.0.2272.76 Safari/537.36'
      # head['user-agent'] = 'curl/7.30.0'
      AsyncTrace.request http, head, body
      [head, body]
    end

    def response(http)
      AsyncTrace.response http
      http #.response = JSON.parse(resp.response)
    end
  end

  EM::HttpRequest.use EmHttpDebug #unless production_env?
end
