#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class NotifyJob
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # 通知频率为15/15/30/180/1800/1800/1800/1800/3600，单位：秒
    # INTVAL = [15, 15, 30, 180, 180, 1800, 1800, 3600, 3600]
    INTVAL = [15, 15, 90, 300, 600, 3600, 7200, 21600, 43200, 86400]
    MAX_TRY = INTVAL.size

    # field :_id, type: Integer, default: -> { AutoIncId.get_next(self.class.name) }
    field :url, type: String
    field :jwt_str, type: String
    # field :jwt_body, type: String, default: ->{ build_jwt_body }
    field :try_allowed, type: Integer, default: MAX_TRY
    field :status, type: String, default: 'new' # %w(new pending succ fail)
    # field :time_elapsed, type: Float
    field :jwt_content, type: Hash
    field :debug, type: Array
    field :try_at, type: Time, default: -> { Time.current + INTVAL[0] }
    # field :job_id, type: BSON::ObjectId
    validates_presence_of  :url, :jwt_str
    belongs_to :pay_order, inverse_of: nil

    expire_after 15.days
    index try_allowed: 1, try_at: 1, status: 1, updated_at: 1
    index({ 'jwt_content.reqSeq23' => 1 }, unique: true, partial_filter_expression: { 'jwt_content.reqSeq23' => { '$exists' => true } })

    # def self.const_missing(klass)
    #   const_set klass, Class.new(self) # 动态生成一个新的的merchant的子类
    # end
    auto_sub_class

    class << self
      # def scan_and_start
      #   h = Hash.default_0
      #   # fixme: con-current issue?
      #   while job = where(:try_allowed.gt => 0, :try_at.lte => Time.current).or(
      #     {:status.in => ['new', 'fail']},
      #     {:status => 'pending', :updated_at.lt => 30.seconds.ago}
      #   ).asc(:updated_at)
      #                 .find_one_and_update(
      #                   {
      #                     :$set => {status: 'pending', updated_at: Time.current},
      #                     :$inc => {try_allowed: -1}
      #                   },
      #                   return_document: :after
      #                 )
      #
      #     h[job.class.name] += 1
      #     job.start
      #   end
      #   h
      # end

      def scan_and_start
        h = Hash.default_0
        # fixme: con-current issue?
        where(:try_allowed.gt => 0, :try_at.lte => Time.current).or(
          {:status.in => ['new', 'fail']},
          {:status => 'pending', :updated_at.lt => 30.seconds.ago}
        ).each do |job|
          job.mg_update '$set': {status: 'pending', updated_at: Time.current}, '$inc': {try_allowed: -1}
          h[job.class.name] += 1
          job.start
        end
        h
      end

      def push(hash)
        create! hash
      end

      def push!(hash)
        push(hash.merge(status: 'pending', try_at: Time.current, try_allowed: MAX_TRY - 1)).start
      end
    end
    # end class

    def start
      time_marked!
      # warn: dns resolved needed!
      if self[:plaintext]
        http = EM::HttpRequest.new(url).post(body: jwt_content.to_json)
      else
        http = EM::HttpRequest.new(url).post(body: jwt_str)
      end
      http.callback do
        if http.response_header.status == 200 && http.response.success?
          update({status: 'succ'}.time_elapsed!(self))
          _trade_log
        else
          job_fail http
        end
      end

      http.errback do
        job_fail http
      end
    end

    def job_fail(http)
      update({status: 'fail', try_at: INTVAL[-try_allowed].seconds.since}.time_elapsed!(self))
      push debug: req_debug_info(http).time_elapsed!(self)
      _trade_log
    end

    def _trade_log
      return unless self[:pay_order_id]
      doc = slice(:status, :time_elapsed).merge(notify_at: updated_at.to_s)
      doc.merge!(notify_fail_debug: debug.last) if status == 'fail'
      TradeLog.log self[:pay_order_id], "merchant <-- pooul notify_send: #{self.class.name}", doc
    end

    def req_debug_info(http)
      h = http.response_header
      {
        try_no: MAX_TRY - try_allowed,
        async_trace_id: http.req_id,
        # taget: http.req.method + ' ' + http.req.uri.to_s,
        http_status: h.http_status.to_s + ' ' + h.http_reason.to_s,
        response_body: http.response.to_s
      }
    end

  end
end
