#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
module Ns
  class Job
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:BgJob) }
    field :status, type: String, default: 'new' # %w(new pending succ fail ex)
    field :prior, type: Integer, default: 20 #任务处理的优先级,从低到高处理.
    # field :time_elapsed, type: Float
    field :retry_allowed, type: Integer, default: 0
    field :debug, type: Hash

    index status: 1, updated_at: 1
    index({created_at: 1}, expire_after_seconds: 3.days)

    class << self
      def fetch_one_and_start
        # fixme: con-current issue?
        job = self.gte(retry_allowed: 0).or(
          {:status.in => ['new', 'fail']},
          {:status => 'pending', :updated_at.lt => 30.seconds.ago}
        ).asc(:prior)
          .find_one_and_update(
            {
              :$set => {status: 'pending', updated_at: Time.current},
              # :$inc => {retry_allowed: -1}
            },
            return_document: :after
          )

        job.tap { |s| s&.start }
        #return job|nil
      end

      def make_job(hash)
        create! hash
      end

      # 供子类任务继承后,调用“立即”任务
      def make_job!(hash)
        make_job(hash.merge(status: 'pending')).start  #fixme: retry_allowed should -1
      end
    end #end class methods

    def start
      time_marked! #测网络耗时
      inc retry_allowed: -1
      perform!
    rescue => ex
      job_fail status: 'ex', debug_doc: ex_debug_info(ex)
    end
    
    def job_succ(status: 'succ', debug_doc: nil)
      _update_status(status, debug_doc)
    end
    
    def job_fail(status: 'fail', debug_doc: nil)
      _update_status(status, debug_doc)
    end

    def _update_status(status, debug_doc)
      r = {status: status, debug: debug_doc}.time_elapsed!(self)
      update r
    end

  end
end


