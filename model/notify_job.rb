#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class NotifyJob
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # 通知频率为15/15/30/180/1800/1800/1800/1800/3600，单位：秒
    INTVAL = [15, 15, 30, 180, 180, 1800, 1800, 3600, 3600]
    MAX_TRY = INTVAL.size

    # field :_id, type: Integer, default: -> { AutoIncId.get_next(self.class.name) }
    field :url, type: String
    field :jwt_str, type: String
    # field :jwt_body, type: String, default: ->{ build_jwt_body }
    field :try_allowed, type: Integer, default: MAX_TRY
    field :status, type: String, default: 'new' # %w(new pending succ fail)
    # field :time_elapsed, type: Float
    field :debug, type: Array
    field :try_at, type: Time, default: -> { Time.current + INTVAL[0] }
    # field :job_id, type: BSON::ObjectId
    validates_presence_of  :url, :jwt_str

    index try_allowed: 1, try_at: 1, status: 1, updated_at: 1

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的merchant的子类
    end

    class << self
      def scan_and_start
        h = Hash.default_0
        # fixme: con-current issue?
        while job = where(:try_allowed.gt => 0, :try_at.lte => Time.current).or(
          {:status.in => ['new', 'fail']},
          {:status => 'pending', :updated_at.lt => 30.seconds.ago}
        ).asc(:updated_at)
          .find_one_and_update(
            {
              :$set => {status: 'pending', updated_at: Time.current},
              :$inc => {try_allowed: -1}
            },
            return_document: :after
          )

          h[job.class.name] += 1
          job.start
        end
        h
      end

      def push(hash)
        create! hash
      end

      def push!(hash)
        push(hash.merge(status: 'pending', try_at: Time.current)).start
      end
    end
    # end class

    def start
      time_marked!
      # warn: dns resolved needed!
      http = EM::HttpRequest.new(url).post(body: jwt_str)
      http.callback do
        if http.response_header.status == 200 && http.response.success?
          update({status: 'succ'}.time_elapsed!(self))
        else
          job_fail http
        end
      end

      http.errback do
        job_fail http
      end
    end

    def job_fail(http)
      update status: 'fail', try_at: INTVAL[-try_allowed].seconds.since
      push debug: req_debug_info(http).time_elapsed!(self)
    end

    def req_debug_info(http)
      t = http.response_header
      {
        http_debug_id: http.req_id,
        # taget: http.req.method + ' ' + http.req.uri.to_s,
        http_status: t.http_status.to_s + ' ' + t.http_reason.to_s,
        resp_body: http.response.strip,
        error: http.error,
        state: http.state
      }
    end

  end
end
