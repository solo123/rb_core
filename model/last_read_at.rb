class LastReadAt
  include Mongoid::MyDbTools
  include Mongoid::Timestamps
  # include Mongoid::SoftDelete

  # field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
  # as_json_filter with: ,without:
  field :last_read_at, type: Integer, default: 0

  def self.get_set user_id, curr_id, type
    where(_id: {user_id: user_id.to_i, type: type}).find_one_and_update(
        {'$set' => {last_read_at: curr_id.to_i}},
        upsert: true,
        return_document: :before
    )[:last_read_at]
  rescue
    0
  end

  def self.get user_id, type
    find_or_create_by(_id: {user_id: user_id.to_i, type: type})[:last_read_at]
  end
end

