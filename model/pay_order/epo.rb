#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Epo < self

      # 商户平台登录帐号：9000010830
      # 商户平台登录密码：7L5t08hv
      # 商户平台密钥：ba26e783f4fa461686492259ed058074

      PAY_TYPE = {
          'wechat.scan' => 'wxQR',
          'alipay.scan' => 'alipayQR',
          'wechat.micro' => 'wxMicro',
          'alipay.micro' => 'alipayMicro',
          'wechat.jsapi' => 'wxPub',
          'wechat.app' => 'wxApp',
          'alipay.jsapi' => 'alipayPub'
      }

      #TargetUrl = 'http://43.247.69.109:8593/collectpay/trade/real_trade'

      HTTP_HOST = 'https://www.yeepay.com'
      TargetUrl = HTTP_HOST + '/app-merchant-proxy/command'
      # TargetUrl = {
      #     pay: HTTP_HOST + '/collectpay/trade/real_trade',
      #     query: HTTP_HOST + '/collectpay/trade/query_trade',
      #     refund: HTTP_HOST + '/collectpay/trade/refund_trade'
      # }

      def generate_hmac(extra_info, key)
          hmac = extra_info.epos_hmac_sign(key)
          return hmac
      end

      def doc_for_pay


        extra_info = {

           p0_Cmd: "EposLinkSale",
           p1_MerId: pay_route.channel_mch_id,
           #p1_MerId: "10013499621",
           p2_Order: id,
           p3_Amt: (self.total_fee.to_f/100).round(2).to_s,
           p4_Cur:"CNY",
           p8_Url:gw_notify_url_get,
           #p8_Url:self[:callback_url],
           po_MessageOriginator: "2"
        }
        key = pay_route.channel_key
        hm  = generate_hmac(extra_info, key)
        extra_info.merge!(hmac: hm,  pr_NeedResponse: "1")
        return extra_info
      end



      def doc_for_query
        extra_info = {

            p0_Cmd: "QueryOrdDetail",
            p1_MerId: pay_route.channel_mch_id,
            #p1_MerId: "10013499621",
            p2_Order: id,
        }
        key = pay_route.channel_key
        hm  = generate_hmac(extra_info, key)
        extra_info.merge!(hmac: hm)
        return extra_info
      end



      def doc_for_refund(refund_order)
        u = {
            version: '1.0',
            mchId: pay_route.channel_mch_id,
            channel: PAY_TYPE[self[:pay_type]],
            outRefundNo: id,
            outTradeNo: Time.now.to_i,
            amount:(self.total_fee).to_f/100
        }
        #puts "doc for refund is #{u}"
        return u
      end

      def doc_from_refund_resp(resp_doc, refund_order)
        {
            code: resp_doc[:status] == 'PASS' ? 0 : 600,
            msg: resp_doc.values_at(:message, :error).join(',')
        }
      end

    end
  end
end
