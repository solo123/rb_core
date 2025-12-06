#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module Cmbc
      extend CommTranDoc


      TRADE_STATE = {
          '0000' => [0, '交易成功'],
          'S' => [0, '支付成功'],
          'REFUND' => [1, '转入退款'],
          'CLOSED' => [3, '已关闭'],
          'REVOKED' => [5, '已撤销'],
          'ERROR' => [10, '支付错误'],
          'ORDERNOTEXIST' => [11, '订单不存在'],
          'FAIL' => [7, '支付失败'],

          'R' => [2, '未支付'],
          'REVERSE' => [4, '已冲正'],
          'INIT' => [8, '订单初始化']
      }

      module_function

      def _translate(r, type, pay_order)
        a = {
            code: r[:tradeStatus] == 'R' || r[:tradeStatus] == 'S'  ? 0 : 1,
            msg: r[:gateReturnMessage]
        }
        a[:msg] = "Success" if a[:code] == 0
        return a unless a[:code] == 0

        # list = %i[code_url pay_url code_img_url appid bank_type fee_type is_subscribe openid sub_appid sub_openid total_fee pay_info token_id sub_is_subscribe
        #           buyer_logon_id buyer_pay_amount buyer_user_id fund_bill_list invoice_amount point_amount receipt_amount
        #         ]
        data = {
            code_url: r[:codeUrl],
            ch_trade_id: r[:channel_no],
            out_trade_id: r[:outChannelNo]
        }

        if pay_order.pay_type == "wechat.scan" || pay_order.pay_type == "alipay.scan"
          if r[:payInfo]
            c_url = Base64.decode64(r[:payInfo])
            data.merge!(code_url: c_url)
          end
        end

        if r[:amount]
          data.merge!(
              total_fee: r[:amount]
          )
        end


        if r[:resultCode]
          trade_state, trade_info = TRADE_STATE[r[:resultCode]]
        else
          trade_state, trade_info = TRADE_STATE[r[:status]]
          data[:time_end] = Time.now.strftime("%Y%m%d%H%M%S")
        end

        if r[:tradeStatus]
          trade_state, trade_info = TRADE_STATE[r[:tradeStatus]]
        end

        # unless type == 'pay'
        #   if r[:trade_state].present?
        #     trade_state, trade_info = TRADE_STATE[r[:trade_state]&.upcase]
        #   elsif r[:pay_result] == '0'
        #     trade_state, trade_info = [0, '交易成功']
        #   end
        # end
        #
        # if type == 'pay' && pay_order[:pay_type]['.micro']
        #   trade_state, trade_info =  [0, '交易成功']
        # end

        data.merge!(trade_state: trade_state, trade_info: trade_info)

        # if pay_order[:pay_type] == 'wechat.jsurl' && r[:token_id].present?
        #   data[:pay_url] = 'https://pay.swiftpass.cn/pay/jspay?token_id=%s&showwxtitle=1' % r[:token_id]
        # end

        a.merge(data: data)
      end

    end
  end
end

