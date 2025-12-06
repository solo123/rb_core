#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class MerchantChannelInfo
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # include Mongoid::SoftDelete

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:MerchantChannelInfo) }
    # as_json_filter without:, with:
    field :actived, type: Boolean, default: true
    default_scope ->{ where(actived: true) }

    belongs_to :merchant, index: true, counter_cache: 'channels_count'
    belongs_to :channel, index: true, counter_cache: 'merchants_count'
    index({channel: 1, merchant_id: 1}, unique: true)

    embeds_many :merchant_accounts
  end

  class MerchantAccount
    include Mongoid::Document
    include Mongoid::Attributes::Dynamic
    include Mongoid::Timestamps::Short
    field :_id, type: Integer, default: -> { AutoIncId.get_next(:MerchantChannelInfo) }

    embedded_in :merchant_channel_info
  end
end
