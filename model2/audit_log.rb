# frozen_string_literal: true

module Ns
  class AuditLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next('Ns::AuditLog::Merchant') } # 公用Merchant的递增id继续增长

    belongs_to :merchant, index: true
    belongs_to :credit_order, index: true
    belongs_to :order, index: true

    belongs_to :auth_user

    belongs_to :user, index: true, inverse_of: nil  #auditor
    
    alias_attribute :audited_at, :created_at
    
    class Merchant < self; end

    class CreditOrder < self; end

    class Order < self; end

    class AuthUser < self; end
    
  end
end
