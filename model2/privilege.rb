# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Privilege
    include Mongoid::MyDbTools
    #include Mongoid::Timestamps
    
    # as_json_filter without:, with:
    # id的这个数字，做为priv的数字代码
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
    
    field :target, type: String
    field :priv_name, type: String
    field :code, type: Integer, default: ->{ AutoIncId.get_next(:privilege_code) }
    field :title, type: String #权限的中文名
    field :note, type: String #备注
    
    # alias_attribute :code, :_id
    
    index({target: 1, priv_name: 1}, unique: true)
    index_unique_sparse :code
    
    SUPER = 0
  end
end
