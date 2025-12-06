class Module
  def auto_sub_class
    instance_eval {
      def const_missing(klass)
        const_set klass, Class.new(self) # 动态生成一个新的的的子类
      end
    }
  end
end

module Ns
class A
  include Mongoid::MyDbTools

  field :a, type: String
  # field :b, type: String
  field :c, type: String, default: 'this is c'

  field :d, type: Integer

  def d=(v)
    p [self[:d], v]

    self[:d] = v
  end
end
end




