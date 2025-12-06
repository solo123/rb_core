#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module NginxHelpers
    extend ActiveSupport::Concern

    # nginx config snippets
    #
    # location /protected/ {
    #   internal;
    #   alias /js/websites/jlr_wxa/public/uploads/; # note the trailing slash
    # }

    def x_sendfile(file_name)
      _url   = '/protected/%s' % file_name
      header = {
        'X-Accel-Redirect' => _url,
        # 'Content-Type' => 'application/json; charset=utf-8',
        'Content-Disposition' => 'attachment; filename=%s' % (file_name.split('/').last),
        'Cache-Control'       => 'no-cache',
        # 'Cache-Control' => 'public, max-age=864000',
        'Accept-Ranges' => 'bytes'
      }
      halt 200, header, _url
    end

    def nginx_redirect(url)
      header = {
        'X-Accel-Redirect' => url,
        'Content-Type'     => 'application/json; charset=utf-8',
        # 'Content-Disposition' => 'attachment; filename=%s.txt' % file_name,
        'Cache-Control' => 'no-cache',
        # 'Cache-Control' => 'public, max-age=864124455',
        #'Access-Control-Allow-Origin' => get_header('origin')
        # 'Accept-Ranges' => 'bytes'
      }
      halt 200, header, url
    end

  end
end
