module Ns # Author: Jason.liu Contact: jminfo@126.com
  class Teacher
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(self.class.name.demodulize) }
    # as_json_filter without:, with:
    has_many :students


  end

  class Student
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(self.class.name.demodulize) }

    belongs_to :teacher

  end
end




BizEvent.send(
  status: 'pay_success',
  step: 'response',
  out_trade_no: 'aaaaa',
  data: {a:1, b:2},
  message: 'pay from testing'
)


module CommFunc
      def b
        puts 'in b', self.name
      end
end
module Ns
  module TranDoc
    module CiticAli2
      extend CommFunc

      module_function
      def a
        puts self.name
      end
    end
  end
end
