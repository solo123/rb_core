# frozen_string_literal: true

module Ns
  class Role
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next('Ns::Role') }
    field :name, type: String
    field :part, type: Integer
    field :use_for, type: Integer
    field :sort, type: Integer

    # 角色类型
    PARTS = {
      1 => 'enterprise', # 核心企业
      2 => 'salesman', # 业务员
      3 => 'supplier', # 供应商
      4 => 'agenter', # 代理商
      5 => 'dealer', # 经销商
      6 => 'pooul', # 普尔翰达
      7 => 'partner', # 合作伙伴
      8 => 'tenant', # 普通商户
      9 => 'group', # 集团商户
    }

    # 适用于
    USE_FOR = {
      1 => 'platform_merchant', # 平台商户
      2 => 'tenant_merchant', # 入驻商户
      3 => 'pooul_merchant', # 普尔翰达
      4 => 'partner_merchant', # 合作伙伴
      5 => 'tenant_merchant', # 普通商户
      6 => 'group_merchant', # 集团商户
    }

    belongs_to :platform_merchant # 归属于哪个平台商户的，最开始有几个通用的

    Privs = {
      basic: [
        # 商户管理
        { code: 111, note: '商户列表' },
        { code: 112, note: '创建商户' },
        { code: 113, note: '编辑商户' },
        { code: 114, note: '停用商户' },
        { code: 115, note: '审核商户' },
        { code: 116, note: '配置付款人' },
        # 交易明细
        { code: 121, note: '自身明细' },
        { code: 122, note: '下级明细' },
        # 统计报表
        { code: 131, note: '自身报表' },
        { code: 132, note: '下级报表' },
        # 账务管理
        { code: 141, note: '账务信息' },
        { code: 142, note: '平台调账' },
        { code: 143, note: '商户之间调账' },
        { code: 144, note: '记账账簿' },
        { code: 145, note: '下级记账账簿' },
        { code: 146, note: '总账簿流水' },
        { code: 147, note: '账户提现' },
        { code: 148, note: '资金归集' },
        # 用户管理
        { code: 151, note: '用户列表' },
        { code: 152, note: '创建用户' },
        { code: 153, note: '编辑用户' },
        { code: 154, note: '删除用户' },
        # 下级用户管理
        { code: 161, note: '下级用户列表' },
        { code: 162, note: '创建下级用户' },
        { code: 163, note: '编辑下级用户' },
        { code: 164, note: '删除下级用户' },
        # 系统工具
        { code: 171, note: '商户分类管理' },
        { code: 172, note: '流水备注管理' },
        { code: 173, note: '失败通知记录' },
        { code: 174, note: '实名认证记录' },
        # 支付权限
        { code: 181, note: '支付功能' },
        # 退款权限
        { code: 191, note: '退款权限' },
      ],
      plugs: [
        # 账单管理
        { code: 511, note: '账单管理' },
        { code: 512, note: '创建账单' },
        { code: 513, note: '编辑账单' },
        # 对账管理
        { code: 521, note: '对账管理' },
        { code: 522, note: '对账审核' },
      ]
    }

    # 获取role的权限
    def get_privs
      if self === Role::Basic # 基类是正的
        self.have_privs
      else # 派生类是负的
        self.basic.have_privs - self.lack_privs
      end
    end

    class Basic < self
      field :have_privs, type: Array # 拥有哪些权限

      has_many :derivations
    end

    class Derivation < self
      field :lack_privs, type: Array # 缺少哪些权限

      belongs_to :basic # 由哪个基类派生的
    end

  end
end
