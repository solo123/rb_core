module Ns # Author: Jason.liu Contact: jminfo@126.com
  class MgCache
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next( self.class.name )}

    # {
    #   _id: key,
    #   data: ***,
    # }
    field :_id, type: String
    field :data #, type: String # Mashal string
    # field :ttl, type: Integer #, default: 300
    field :expired_at, type: Time
    field :ref, type: Integer, default: 0
    field :locked, type: Integer, default: 0

    expire_after 6.hours, field_name: 'expired_at'

    # $mg = self.mongo_client
    def self.fetch(cache_key, ttl: 5.minutes, force: true) # key就是_id, ttl:seconds
      return yield if force

      ts = Time.current
      # cache_key = cache_key.flatten.join('/')
      c = MgCache.where(:id => cache_key, :expired_at.gt => ts).first

      # cache miss
      if c.nil?
        c = MgCache.where(:id => cache_key).find_one_and_update(
            {
                :$inc => {locked: 1},
                # :$set => {expired_at: ts}
            },
            return_document: :after,
            upsert: true
        )

        # 拿到令牌
        if c[:locked] == 1
          begin
            data = yield
            expired_at = (data.blank? && 15.seconds || ttl).since
            # REVIEW: should i Marshal this?
            c.update data: data, expired_at: expired_at, ref: 0 # update可以更新updated_at, 而set则不会。
          rescue
            c.inc locked: -1 # 释放令牌
            raise
          end
        # 没拿到，有其它进程在处理
        else
          c.reload
        end

        c.inc locked: -1 # 释放令牌
      end

      c.inc ref: 1
      c.data
    end

    def ttl
      expired_at.to_i - Time.current.to_i
    end
  end
end
