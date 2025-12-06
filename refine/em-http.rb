#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module EventMachine
  class HttpClient
    attr_accessor :req_id #用于Debug的追踪request

    def error
      @error.respond_to?(:new) ? @error.to_s + ': ' + @error.new.message : @error
    end

    def resp_ok?
      response_header.successful?
    end
  end
end

module EventMachine
  module Deferrable
    alias on_timeout timeout

    def on_succeed(&block)
      @callbacks = []
      callback(&block)
    end
    alias on_finish on_succeed


    def on_fail(&block)
      @errbacks = []
      errback(&block)
    end

    def notify(*objs)
      (@js_receivers ||= []).concat(objs) unless @deferred_status.in? %i(succeeded failed)
      self
    end

    def receivers
      @js_instance ||= AppRecver.new @js_receivers
    end

    def cancel_all_cb
      @callbacks&.clear
      @errbacks&.clear
    end

    # --class
    class AppRecver
      def initialize(arr)
        @arr = arr || []
      end

      def succeed(*args)
        while t = @arr.pop
          t.succeed(*args)
        end
      end
      alias notify succeed

      def fail(*args)
        while t = @arr.pop
          t.fail(*args)
        end
      end

      def empty?
        @arr.empty?
      end
    end

  end
end
