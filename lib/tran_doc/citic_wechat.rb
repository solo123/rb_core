#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module CiticWechat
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
        'FAIL'   => [7, '支付失败'],
        'INIT'       => [8, '订单初始化']
      }

      module_function
      def _translate(r, type, pay_order)
        a = {
          code: r[:return_code].upcase == 'SUCCESS' ? 0 : 600,
          msg:  r[:return_msg]
        }

        return a unless a[:code] == 0

        flist = %i[appid sub_appid prepay_id code_url openid sub_openid is_subscribe
                  sub_is_subscribe cash_fee bank_type total_fee fee_type
                 ]
        data = {
          # result_code:  r[:result_code].to_i, #fixme:  "result_code":"SUCCESS",
          out_trade_id: r[:transaction_id],
          ch_trade_id:  r[:transaction_id],
          appid: r[:appid],
          sub_appid: r[:sub_appid],
          openid: r[:openid],
          sub_openid: r[:sub_openid],
          is_subscribe: r[:is_subscribe],
          sub_is_subscribe: r[:sub_is_subscribe],
          bank_type: r[:bank_type]
        }.merge(r.slice(*flist))

        # trade_state, trade_info = TRADE_STATE[r[:result_code]]

        if type.in?(['notify', 'query'])
          trade_state, trade_info = TRADE_STATE[r[:trade_state] || r[:result_code]]
        end

        if type == 'notify' && r[:trade_state] == 'SUCCESS'
          pay_order.update ch_order_id: resp_doc[:refund_id], ch_trans_id: resp_doc[:transaction_id], status: 1
        end

        # puts 'type=', type, 'pay_type=', pay_order[:pay_type] , 'pr=', r[:pay_result]
        if type == 'pay' && pay_order[:pay_type] == 'wechat.micro'
          trade_state, trade_info = r[:result_code] == 'SUCCESS' ? [0, '交易成功'] : [6, r[:err_code].to_s + ',' + r[:err_code_des].to_s]
        end
        if type == 'pay' && pay_order[:pay_type] == 'wechat.jsapi'
          pay_info={
              appId: r[:appid],
              timeStamp: Time.now.to_i.to_s,
              nonceStr: r[:nonce_str],
              package: "prepay_id=" + r[:prepay_id],
              signType: "MD5",
          }
          sign_str = pay_info.to_signing_str + "&key=" + pay_order.pay_route[:sp_key]
          pay_sign = digest_md5(sign_str)
          pay_info.merge!(paySign: pay_sign)
          data.merge!(pay_info: pay_info.to_json)
        end

        data.merge!(trade_state: trade_state, trade_info: trade_info)
        a.merge(data: data)
      end

    end
  end
end
