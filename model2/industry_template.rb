# frozen_string_literal: true

module Ns
  class IndustryTemplate
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:IndustryTemplate) }
    field :in_name, type: String # 内部名称
    field :out_name, type: String # 外部名称
    field :industry_name, type: String # 适用行业
    field :logo, type: String # 行业logo
    field :use_count, type: Integer, default: 0 # 客户数量
    field :is_default, type: Boolean, default: false # 是否默认版本

  end
end

