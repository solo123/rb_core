#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Alipay < self
      include AlipaySignTools
      def basic_info
        {
          # appid:      sp_appid,
          # mch_id:     sp_mch_id,
          # sub_mch_id: channel_mch_id
        }
      end
    end
  end
end
