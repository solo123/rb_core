module Ns # Author: Jason.liu Contact: jminfo@126.com
  class ErrLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:ErrLog) }
    as_json_filter with: %w(debug)
    default_scope { desc(:id) }
    index({created_at: 1}, expire_after_seconds: 2.days)
  end
end
