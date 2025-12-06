require 'eventmachine'
require 'evma_httpserver'
require 'em-http'
require 'json'

module MyHttpServer
  include EM::HttpServer

  def process_http_request
    url = 'http://es5.taguage.com'
    http = EM::HttpRequest.new(url).get
    http.callback {
      send_json url: url, status: http.response_header.status, size: http.response.size
    }
    http.errback {
      send_json url: url, error: http.error, status: 500
    }
  end

  def send_json(hash)
    response = EM::DelegatedHttpResponse.new(self)
    response.status = 200
    response.content_type 'application/json'
    response.content = hash.to_json
    response.send_response
  end
end

EM.run {
  EM.start_server '127.0.0.1', 8080, MyHttpServer
  puts 'Em-Server running 127.0.0.1@8080 ....'
}



EM.run do
http = EM::HttpRequest.new('https://rdev.taguage123.com/debug/t1').post(body: 'aabbcc')

http.callback do |s|
  p http.class, s.class, '---',  http.response_header.class, http.response.class
end

http.errback do |s|
  p http.class, '!!!', s.class, '---', http.error.class, http.error
end

end
