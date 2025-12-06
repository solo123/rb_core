# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com
require_relative 'privilege'
module Ns
  class MerchantUserBinding
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
    
    field :self_privs, type: Array, default: [Privilege::SUPER]   #对当前此商户的权限
    field :desc_privs, type: Array, default: [Privilege::SUPER]   #对子孙商户的权限。
    # field :invitor_id, type: Integer
    field :expired_at, type: Time, default: ->{ 100.years.since }

    belongs_to :user, inverse_of: nil
    belongs_to :merchant, index: true, inverse_of: nil
    belongs_to :invitor, class_name: 'Ns::User', index: true, inverse_of: nil
    
    index({user_id: 1, merchant_id: 1}, unique: true)
    expire_after 0, field_name: 'expired_at'
  end
  
  class BindingCode
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # as_json_filter without:, with:
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
    field :merchant_id, type: String
    field :self_privs, type: Array, default: []
    field :desc_privs, type: Array, default: []
    
    field :invitor_id, type: Integer
    
    field :expired_at, type: Time#, default: ->{ 10.years.since }
    
    # alias_attribute :binding_code, :_id
    # belongs_to :user, index: true  #created_by
    expire_after 0, field_name: 'expired_at'
  end
end
