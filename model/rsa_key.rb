#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class RsaKey
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:RsaKey) }
    # as_json_filter without:, with:
    field :private_key, type: String
    field :public_key, type: String
    field :share_key, type: String

    # attr_readonly :private_key, :public_key

    Cache = {
      pay_route: {}, # {id: {private_key: **, public_key: **}}
      merchant:  {}
    }

    # 生成并获取系统的自身rsa_key_pair
    def self.sys_key(type)
      app_id = -1
      Merchant.fetch(app_id, type)
    end

    # 当key改变时，将缓存失效
    after_update do |s|
      if s.private_key_changed? || s.public_key_changed?
        Cache[s.class.name.demodulize.underscore.to_sym].delete s.id
      end
    end
  end
end #end_module
