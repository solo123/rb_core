#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
module Ns
  class AppLock
    include Mongoid::MyDbTools
    # include Mongoid::Timestamps

    field :_id, type: String
    field :lock_at, type: Time
    field :lock_cnt, type: Integer, default: 0

=begin
{
  _id: lock_str: ***,
  locked: true|false,
  locked_at: ts
  locked_by: pid
}
=end
    def self.mutex(lock_str)
      d = where(_id: lock_str).find_one_and_update(
        {
          '$set': {lock_at: Time.current},
          '$inc': {lock_cnt: 1}
        },
        upsert: true,
        return_document: :after
      )

      if d.lock_cnt == 1
        begin
          yield
        ensure
          d.mg_update '$inc' => {lock_cnt: -1}
        end
      else
        d.mg_update '$inc' => {lock_cnt: -1}
        Debug.log(title: 'lock %s fail:(%s)' % [lock_str, d&.lock_cnt])
        nil
      end
    end

  end
end
