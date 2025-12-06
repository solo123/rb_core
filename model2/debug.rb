#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Debug
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:Debug) }
    index({created_at: 1}, expire_after_seconds: 7.days) # auto expirecy

    class << self
      def log(doc)
        create doc.merge(occured_at: Time.current.to_s) # if development_env?
        # 20200927 add ip限制
        if doc[:title] == 'ip_limit_log'
          IpBlack.create(ip: doc[:ip]) if Debug.where(ip: doc[:ip], created_at: { '$gte' => 30.minutes.ago }).count > 100
        end
      end

      def log_ex(e, extra = {})
        log ex_debug_info(e).merge(extra)
      end
    end
  end
end
