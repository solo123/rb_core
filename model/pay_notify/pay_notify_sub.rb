#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayNotify

    # class Dianzi < PayNotify
    #   def pay_order_id_key_name
    #     :orderNo
    #   end
    # end


    Epo = Class.new(self) do
      def pay_order_id_key_name
        return :r6_Order
      end
    end
  end
end
