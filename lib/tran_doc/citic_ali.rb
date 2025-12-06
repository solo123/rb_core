#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module CiticAli
      extend CommTranDoc

      module_function

      TRADE_STATE = {
        'TRADE_SUCCESS'  => [0, '交易成功'],
        'REFUND'         => [1, '转入退款'],
        'NOTPAY'         => [2, '未支付'],
        'TRADE_CLOSED'   => [3, '已关闭'],
        'REVERSE'        => [4, '已冲正'],
        'REVOKED'        => [5, '已撤销'],
        'USERPAYING'     => [6, '支付中'],
        'PAYERROR'       => [7, '支付失败'],
        'WAIT_BUYER_PAY' => [8, '订单初始化'],
        'TRADE_FINISHED' => [9, '交易结束']
      }

      def _translate(orig_doc, type, pay_order)
        # return {}
        r = type == 'notify' ? orig_doc : orig_doc.values.first
        r.symbolize_keys!

        if type == 'notify'
          a = {
            code: 0,
            msg:  r[:trade_status]
          }
        else
          a = {
            code: r[:code] == '10000' ? 0 : 600,
            msg:  r.values_at(:msg, :sub_code, :sub_msg).join(',')
          }

          return a unless a[:code] == 0
        end

        flist = %i[
                    buyer_logon_id buyer_pay_amount buyer_user_id
                    invoice_amount point_amount receipt_amount
                    seller_email seller_id subject body app_id auth_app_id auth_appid
                 ]

        data = {
            result_code:  r[:sub_code],
            out_trade_id: r[:trade_no],
            trade_id:  r[:out_trade_no],
            code_url:  r[:qr_code],
            appid: r[:app_id],
            total_fee: r[:total_amount] && r[:total_amount].to_f * 100,
            time_end:  r[:send_pay_date] && r[:send_pay_date].to_time.to_i,
            openid:    r[:open_id],
            bank_type: (r[:fund_bill_list][0][:fund_channel] rescue nil),
            # t: r[:fund_bill_list][0]
            ch_trade_id:  r[:trade_no]
        }.merge(r.slice(*flist))


        if type == 'notify'
          p = JSON(r[:fund_bill_list])
          bank_type_p = p[0]["fundChannel"] rescue nil
          data.merge!(bank_type: bank_type_p)
        end

        trade_state, trade_info = TRADE_STATE[r[:trade_status]]
        # puts 'type=', type, 'pay_type=', pay_order[:pay_type] , 'pr=', r[:pay_result]
        if type == 'pay' && pay_order[:pay_type] == 'alipay.micro'
          trade_state, trade_info = a[:code] == 0 ? [0, '交易成功'] : [6, r[:sub_code].to_s + r[:sub_msg].to_s]
        end

        data.merge!(trade_state: trade_state, trade_info: trade_info)
        a.merge(data: data)
      end

    end
  end
end
