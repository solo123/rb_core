# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    class Wechat
      class Pay
        field :prepay_id, type: String
        # micro_pay?的真奇怪状态

        def _uniformed
          s = self
          data = {}

          #pay_info的处理，供前端调起支付。
          if prepay_id?
            if pay_order.pay_type.in? %w[wechat.jsapi wechat.jsminipg]
              pay_info = {
                appId:     pay_order.jsapi_pay? ? s[:appid] : s[:sub_appid],
                timeStamp: Time.current.to_i,
                nonceStr:  nonce_str,
                package:   'prepay_id=' + prepay_id,
                signType:  'MD5',
              }
              pay_info[:paySign] = pay_route.signature(pay_info)
              data.merge!(pay_info: pay_info.to_json)

            elsif pay_order.app_pay?
              # appId，partnerId，prepayId，nonceStr，timeStamp，package。注意：package的值格式为Sign=WXPay
              pay_info        = {
                appid:     s[:sub_appid],
                partnerid: s[:sub_mch_id],
                prepayid:  prepay_id,
                package:   'Sign=WXPay',
                noncestr:  nonce_str,
                timestamp: Time.current.to_i,
              }
              pay_info[:sign] = pay_route.signature(pay_info)
              data.merge!(pay_info: pay_info.to_json)
            end
          end

          #micro支付有些特殊，只有同步返回，没有通知
          # 当无需要密码时，当场知道支付是否成功
          # 需要密码时，只返回USERPAYING,需要商户去轮询是否成功。
          #
          # 如果支付结果仍为USERPAYING，则每隔5秒循环调用【查询订单API】判断实际支付结果，
          # 如果用户取消支付或累计30秒用户都未支付，商户收银台退出查询流程后继续调用【撤销订单API】撤销支付交易。
          #
          # SYSTEMERROR 系统超时 请立即调用被扫订单结果查询API，查询当前订单状态，并根据订单的状态决定下一步的操作。
          if pay_order.micro_pay?
            po_data = self.slice(:appid, :sub_appid, :openid, :sub_openid, :bank_type, :fee_type, :is_subscribe, :sub_is_subscribe)
            pay_order.update po_data
            pay_order.update out_trade_id: out_trade_id if out_trade_id?

            data.merge!(trade_state_info)
          else
            data.merge!(trade_state_info('USERPAYING'))
          end

          # # 20180928 fix: wap支付需要给用户返回mweb_url
          if pay_order.wap_pay?
            data.merge!(mweb_url: s[:mweb_url])
          end

          # comm_resp_info = slice(:prepay_id, :code_url, :out_trade_id) + pay_order.slice(:merchant_id, :mch_trade_id, :_id).rename_keys(_id: 'trade_id')
          comm_resp_info + data
        end

      end
    end
  end
end
