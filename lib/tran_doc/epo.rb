#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module Epo
      extend CommTranDoc


      TRADE_STATE = {
          'PROCESS' => [2, '未支付'],
          'INIT' => [2, '未支付'],
          'SUCCESS' => [0, '支付成功'],
          'CANCELED' => [3, '已关闭']
      }

      module_function

      def _translate(r, type, pay_order)
        a = {
            code: r[:r1_Code] == '1'  ? 0 : 1,
            msg: r[:errorMsg].to_s,
        }
        if a[:code] == 0
          a[:msg] = "Success"
        end

        if r[:r0_Cmd] == "QueryOrdDetail" && r[:r1_Code] =="50"
          a[:code] = 0
          a[:msg] = "Success"
        end

        return a unless a[:code] == 0

        # list = %i[code_url pay_url code_img_url appid bank_type fee_type is_subscribe openid sub_appid sub_openid total_fee pay_info token_id sub_is_subscribe
        #           buyer_logon_id buyer_pay_amount buyer_user_id fund_bill_list invoice_amount point_amount receipt_amount
        #         ]
        data = {
            code_url: r[:r_SaleLink]
        }

        if r[:r3_Amt] && r[:r3_Amt]!= ""
          data.merge!(
              total_fee: (r[:r3_Amt].to_f * 100).to_s
          )
        end

        if r[:r0_Cmd] == "QueryOrdDetail" && r[:r1_Code] =="50"
          trade_state, trade_info = TRADE_STATE['INIT']
        end

        if r[:r0_Cmd] == "Buy" && r[:r1_Code] =="1"
          trade_state, trade_info = TRADE_STATE['SUCCESS']
          data[:end_time]=r[:rp_PayDate]
        end


        if r[:rb_PayStatus] && r[:rb_PayStatus]!= ""
          trade_state, trade_info = TRADE_STATE[r[:rb_PayStatus]]
          data[:time_end]=r[:ry_FinshTime]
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

