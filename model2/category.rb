#frozen_string_literal: true

module Ns
  class Category
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:Category) }
    # field :parent_id, type: String # 父级id
    field :level_code, type: String # 层级识别代码, 3位base64 chars
    field :name, type: String # 名称
    field :merchant_id, type: String # 商户id，一般是平台商户
    # field :rate, type: Integer # 默认比例，万分之，在医美这个项目要用到此字段
    field :status, type: String, default: 1 # 1: 可用, 2: 不可用

    belongs_to :parent, index: true, :class_name => 'Ns::Category', :inverse_of => :children
    has_many :children, :class_name => 'Ns::Category', :inverse_of => :parent

    index({ merchant_id: 1, level_code: 1 }, unique: true)

    validates_uniqueness_of :name, scope: [:merchant_id, :parent_id, :status], message: '不可重复'

    before_create do |s|
      k = s[:parent_id].to_i == 0 ? '' : s.parent.level_code
      s[:level_code] = k + c64s(AutoIncId.get_next('category_level_code_' + s.merchant_id + k))
    end

    T64 = [*'0'..'9', *'a'..'z', *'A'..'Z', '-', '_']
    def c64s(n)
      s = format('%018b', n)
      app_raise :level_code_too_long if s.size != 18
      r = +''
      3.times { |i| r << T64[s[6 * i, 6].to_i(2)] }
      r
    end

    # 查下几级的正则
    def next_regexp count = 1
      /^#{level_code}.{#{count * 3}}$/
    end

    # 下一级
    def next_level
      Merchant.where(level_code: next_regexp)
    end

    # 下两级
    def next_two_level
      Merchant.where(level_code: next_regexp(2))
    end

    # 获取对应费率，有变种时优先取变种的费率
    def get_rate merchant_id
      cv = CategoryVariant.where(status: 1, merchant_id: merchant_id, category_id: self.id).first
      r = cv.present? ? cv.rate : self.rate
      r
    end
  end

  class CategoryVariant
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:CategoryVariant) }
    field :merchant_id, type: String # 入驻商户id，医美这边针对每一个渠道商会有特殊比例
    field :category_id, type: Integer # 入驻商户针对哪一个项目做出的比例调整
    field :rate, type: Integer # 特殊比例，万分之，在医美这个项目要用到此字段
    field :status, type: Integer, default: 1 # 1: 可用, 2: 不可用

    belongs_to :category

    # index({ merchant_id: 1, category_id: 1 }, unique: true)

    def category_info
      
    end
  end
end
