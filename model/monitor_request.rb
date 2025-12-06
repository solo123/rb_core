#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class MonitorRequest
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(self.class.name) }
    # as_json_filter without:, with:

    def self.log(app, resp)
      t = app.env
      return unless app.monitor_paths.any? { |path| t['REQUEST_PATH'].include?(path) }
      self.create(
        request: {
          url:           "#{t['REQUEST_METHOD']} #{app.request.url}",
          body:          app.get_body,
          query_parsed:  app.get_body_query!,
          occur_time:    Time.current.to_s,
          # ip:            app.user_ip
        },
        resp: {
          content_type: app.response.content_type,
          body: resp
        }
      )
    end
  end
end
