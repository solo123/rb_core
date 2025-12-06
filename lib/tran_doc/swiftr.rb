#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module Swiftr
      extend CommTranDoc


      TRADE_STATE = {
        'SUCCESS'    => [0, '交易成功'],
        'REFUND'     => [1, '转入退款'],
        'NOTPAY'     => [2, '未支付'],
        'CLOSED'      => [3, '已关闭'],
        'REVERSE'    => [4, '已冲正'],
        'REVOKED'    => [5, '已撤销'],
        'USERPAYING' => [6, '支付中'],
        'PAYERROR'   => [7, '支付失败'],
        'INIT'       => [8, '订单初始化']
      }

      module_function
      def _translate(r, type, pay_order)
        a = {
          code: r[:status] == '0' ? 0 : 1,
          msg:  r[:message]
        }

        if a[:code] == 0
          a[:msg] = "SUCCESS"
        end

        return a unless a[:code] == 0

        list = %i[code_url pay_url code_img_url appid bank_type fee_type is_subscribe openid sub_appid sub_openid total_fee pay_info token_id sub_is_subscribe
                  buyer_logon_id buyer_pay_amount buyer_user_id fund_bill_list invoice_amount point_amount receipt_amount
                ]
        data = {
          result_code:  r[:result_code].to_i,
          out_trade_id: r[:out_transaction_id],
          ch_trade_id:  r[:transaction_id]
        }.merge(r.slice(*list))

        unless type == 'pay'
          if r[:trade_state].present?
            trade_state, trade_info = TRADE_STATE[r[:trade_state]&.upcase]
          elsif r[:pay_result] == '0'
            trade_state, trade_info = [0, '交易成功']
          end
        end

        if type == 'pay' && pay_order[:pay_type]['.micro']
          trade_state, trade_info = r[:result_code] == '0' ? [0, '交易成功'] : [6, r[:err_code] + r[:err_msg]]
        end

        data.merge!(trade_state: trade_state, trade_info: trade_info)

        if pay_order[:pay_type] == 'wechat.jsurl' && r[:token_id].present?
          data[:pay_url] = 'https://pay.swiftpass.cn/pay/jspay?token_id=%s&showwxtitle=1' % r[:token_id]
        end

        a.merge(data: data)
      end

    end
  end
end

