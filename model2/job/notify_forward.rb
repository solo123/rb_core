#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
module Ns
  class Job
    class NotifyForwardJob < self

      field :data, type: String #JSON str notify merchant
      field :url, type: String

      def perform!
        AsyncHttp.post(url, body: data, head: HttpJsonHeader).notify(self)

        callback do |http|
          if http.response.success?
            job_succ
          else
            job_fail debug_doc: req_debug_info(http)
          end
        end

        errback do |debug_doc|
          job_fail debug_doc: debug_doc
        end
      end

    end
  end
end
