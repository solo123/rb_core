#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class AsyncTrace
    include Mongoid::MyDbTools
    # include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:AsyncTrace) }
    index({created_at: 1}, expire_after_seconds: 7.days) # auto expirecy

    class << self
      def log(doc)
        create doc.merge(occured_at: Time.current.to_s) # if development_env?
      end

      def log_ex(e, extra = {})
        log ex_debug_info(e).merge(extra)
      end

      def request(http, head, body)
        r = http.time_marked!.req
        d = log(
          target: r.method + ' ' + r.uri.to_s,
          http_status: 'pending..........',
          request: {
            headers: head,
            query: r.query,
            body: body
          }.compact
        )
        http.req_id = d.id
        http.errback {
          where(id: d.id).update http_errback: req_debug_info(http).slice(:http_status, :error, :state)
        }
      end

      def response(http)
        h = http.response_header
        n = http.response.to_s.encode('UTF-8', {:invalid => :replace, :undef => :replace, :replace => '?'})
        where(id: http.req_id).update(
          http_status: h.http_status.to_s + ' ' + h.http_reason.to_s,
          response: {
            headers: h.raw,
            body: n  # 应该根据响应头，来自动解析响应内容
          },
          time_elapsed: http.time_elapsed
        )
      end
    end

  end
end
