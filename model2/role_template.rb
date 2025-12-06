# frozen_string_literal: true

module Ns
  class RoleTemplate
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next('Ns::RoleTemplate') }
    field :name, type: String # 名称
    field :subject, type: Integer # 项目
    field :use_for, type: Integer # 适用于
    field :sort, type: Integer # 排序
    field :codes, type: Array # 权限集合

    belongs_to :merchant # 归属于哪个商户

    SUBJECT = {
      11 => 'mby', # 美宝易,
      12 => 'zcy', # 租赁e,
    }

    # 适用于
    USE_FOR = {
      1 => 'pooul_merchant', # 普尔翰达
      2 => 'partner_merchant', # 合作伙伴
      3 => 'tenant_merchant', # 普通商户
      4 => 'group_merchant', # 集团商户
      5 => 'platform_merchant', # 平台商户
      6 => 'tenant_merchant', # 入驻商户
      7 => 'comm_admin', # 普通管理员
    }

  end
end
