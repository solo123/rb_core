#frozen_string_literal: true

module Ns
  class PushMessage
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:PushMessage) }
    field :title, type: String # 消息标题
    field :merchant_ids, type: Array

    has_many :single_messages
    belongs_to :merchant

    TLIST = [:_id, :merchant_ids, :merchant_id, :created_at, :updated_at]

    after_create do |s|
      merchant_ids.each do |mid|
        SingleMessage.create!(self.except(*TLIST).merge(merchant_id: mid, push_message_id: self.id))
      end
    end

  end

  class SingleMessage
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:SingleMessage) }
    field :read_status, type: Boolean, default: false

    belongs_to :push_message
    belongs_to :merchant

    as_json_filter methods: %i[merchant_info]

    def merchant_info
      merchant.basic_info
    end

  end
end
