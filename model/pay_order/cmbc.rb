#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Cmbc < self

      # 商户平台登录帐号：9000010830
      # 商户平台登录密码：7L5t08hv
      # 商户平台密钥：ba26e783f4fa461686492259ed058074

      PAY_TYPE = {
          'wechat.scan' => 'API_WXQRCODE',
          'alipay.scan' => 'API_ZFBQRCODE',
          'wechat.micro' => 'API_WXSCAN',
          'alipay.micro' => 'API_ZFBSCAN',
          'wechat.jsapi' => 'H5_WXJSAPI',
          'alipay.jsapi' => 'H5_ZFBJSAPI',
          'wechat.jsurl' => 'WXPN'
      }

      #TargetUrl = 'http://43.247.69.109:8593/collectpay/trade/real_trade'

      HTTP_HOST = 'http://wxpay.cmbc.com.cn:1080/mobilePlatform/appserver'
      TargetUrl = {
          pay: HTTP_HOST + '/lcbpPay.do',
          query: HTTP_HOST + '/paymentResultSelect.do',
          refund: HTTP_HOST + '/cancelTrans.do'
      }


      def doc_for_pay

        u = {
            #platformId: "A00012017050000000545",
            #merchantNo: "M29002017090000029160",
            platformId: "A00012017060000000691",
            merchantNo: "M29002017120000031077",
            merchantSeq: id,
            mchSeqNo: id,
            selectTradeType: PAY_TYPE[self.pay_type],
            amount: self.total_fee,
            orderInfo: self.body,
            #notifyUrl: "http://pooul.free.ngrok.cc/notify",
            notifyUrl: gw_notify_url,
            transDate: Time.now.strftime("%Y%m%d"),
            transTime: Time.now.strftime("%Y%m%d%H%M%S") + rand(100..999).to_s,
            #userId: "2088102170360594"
        }

        if %w(wechat.micro alipay.micro).include?(self.pay_type)
          puts "auth code here is #{self.auth_code}"
          puts "encoded auth code is #{Base64.encode64(self.auth_code)}"
          auth_code = Base64.encode64(self.auth_code).chop
          u.merge!(remark: auth_code)
        end

        if %w(wechat.jsapi).include?(self.pay_type)
          u.merge!(subAppId: self.sub_appid, subOpenId: self.sub_openid)
        end

        if %w(alipay.jsapi).include?(self.pay_type)
          u.merge!(userId: self.sub_openid)
        end

        puts "doc for payment is #{u}"

        return u
      end

      QService = {
        notify: 'wx.gateway.status',
        qq: 'qq.gateway.status',
        alipay: 'zfb.gateway.status'
      }

      def doc_for_query
        u = {
            #platformId: "A00012017050000000545",
            #merchantNo: "M29002017090000029160",
            platformId: "A00012017060000000691",
            merchantNo: "M29002017120000031077",
            merchantSeq: id,
            tradeType: 1
        }

        puts "merchantSeq is #{id}"
        return u
      end


      def doc_for_refund(refund_order)
        u = {
            platformId: "A00012017060000000691",
            merchantNo: "M29002017120000031077",
            merchantSeq: refund_order.pay_order.id,
            orderAmount: refund_order.refund_fee
        }

        puts "refund doc is #{u}"
        return u
      end

      def doc_from_refund_resp(resp_doc, refund_order)
        puts "resp doc is #{resp_doc}"

        {
            code: resp_doc[:tradeStatus] == 'S' ? 0 : 1,
            msg: resp_doc[:gateReturnMessage]
        }
      end

    end
  end
end
