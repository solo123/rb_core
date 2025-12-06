#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module Bjrcb
      extend CommTranDoc

      TRADE_STATE = {
        'SUCCESS'    => [0, '交易成功'],
        'REFUND'     => [1, '转入退款'],
        'NOTPAY'     => [2, '未支付'],
        'CLOSED'      => [3, '已关闭'],
        'REVERSE'    => [4, '已冲正'],
        'REVOKED'    => [3, '已关闭'],
        'USERPAYING' => [6, '支付中'],
        'PAYERROR'   => [7, '支付失败'],
        'FAIL'   =>     [10, '交易失败'],
        'INIT'       => [8, '订单初始化']
      }

      module_function
      def _translate(orig_doc, type, pay_order)
        r = orig_doc
        a = {
          code: r[:return_code] == 'SUCCESS' || r[:result_code] == 'CLOSED' || r[:result_code]== 'FAIL' ? 0 : 1,
          msg:  r[:return_msg],
          data: {}
        }
        # a = ErrMsg.get(r[:return_code].downcase)
        if type == "query" && r[:result_code] == 'CLOSED'
          a[:msg] = "SUCCESS"
        end

        if type == "query" && r[:result_code] == 'FAIL'
          a[:msg] = "SUCCESS"
        end

        return a unless a[:code] == 0

        list = %i[
          prepay_id code_url openid is_subscribe bank_type total_fee fee_type
          buyer_logon_id device_info store_name
        ]
        data = {
          result_code:  r[:result_code].to_i,
          out_trade_id: r[:wechat_transaction_id] || r[:alipay_transaction_id],
          ch_trade_id:  r[:transaction_id],
          pay_info: r[:pay_json]
        }.merge(r.slice(*list))

        unless type == 'pay'
          trade_state, trade_info = TRADE_STATE[r[:trade_state]&.upcase]
        end


        #
        if type == 'pay' && pay_order[:pay_type]['.micro']
          trade_state, trade_info = TRADE_STATE[r[:trade_state]&.upcase]
          unless trade_state == 0
            trade_info +=  r[:err_code].to_s + r[:err_code_des].to_s
          end
        end

        data.merge!(trade_state: trade_state, trade_info: trade_info)

        a.merge(data: data)
      end

    end
  end
end

