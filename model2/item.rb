#frozen_string_literal: true

module Ns
  class Item
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:Item) }
    field :en_name, type: String # 英文名
    field :cn_name, type: String # 中文名
    field :subject, type: Integer # 类型
    field :parameters, type: Array # 可选参数
    field :sort, type: Integer # 排序
    field :list_show, type: Boolean # 列表展示
    field :as_cond, type: Boolean # 作为条件筛选
    field :need_export, type: Boolean # 需要导出
    field :params_control, type: Boolean # 流程控制
    field :is_required, type: Boolean, default: false # 是否必填

    belongs_to :merchant, index: true

    validates_uniqueness_of :en_name, scope: [:merchant_id, :_type]

    SUBJECT = {
      1 => 'text', # 单行文本
      2 => 'date', # 时间格式
      3 => 'textarea', # 多行文本
      4 => 'key_marker', # 重点标记
      5 => 'select', # 下拉选择
    }

    class Merchant < self
    end

    class TradeOrder < self
    end

    class PushMessage < self
    end

    class PayOrder < self
    end

    class CreditOrder < self
    end
    
  end
end
