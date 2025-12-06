#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Wechat < self
  
      HTTP_HOST = 'https://api.mch.weixin.qq.com'
      TargetUrl = {
          pay: HTTP_HOST + '/pay/unifiedorder',
          micro: HTTP_HOST + '/pay/micropay',
          query: HTTP_HOST + '/pay/orderquery',
          refund: 'https://api.mch.weixin.qq.com/secapi/pay/refund',
          refund_query: 'https://api.mch.weixin.qq.com/pay/refundquery',
          close: 'https://api.mch.weixin.qq.com/pay/closeorder'
      }
      
      def pay(pay_order)
      
      end

      def doc_for_pay(s) #s = pay_order
        flist = %i[
          body total_fee spbill_create_ip auth_code sub_appid
          sub_openid buyer_id device_info product_id is_minipg
        ]
  
        u = s.slice(*flist).merge(
            # attach: params[:attach],
            out_trade_no: s.id,
            # time_start: ts.strftime('%Y%m%d%H%M%S'),
            # time_expire: te.strftime('%Y%m%d%H%M%S'),
            notify_url: (s[:pay_type]['micro'] ? nil : gw_notify_url),
            trade_type: (s[:pay_type]['micro'] ? nil : PAY_TYPE[s[:pay_type]])
        ).merge(comm_doc)
        #puts "u is #{u}"
        return u
      end
      
      
      def post_content_type
        Hash.new(:xml)
      end

      def resp_content_type
        Hash.new(:xml)
      end

      def share_key
        # '5d4b801c0f226edfe1a325d0'
        sp_key
      end


      def validated_resp_doc(resp_body, act)

        #puts 'aa', resp_body, 'bb', '|||', act, '--', resp_content_type[act], 'gg'
        #puts "resp_body is #{resp_body}"
        doc = case resp_content_type[act]
                when :json, nil
                  Json(resp_body)
                when :xml
                  Hash.from_simple_xml(resp_body)
                when :qstr
                  Hash.from_qstr(resp_body)
                when :hash
                  resp_body
              end
        # doc
        if !doc[:sign] && doc[:return_msg]
          return doc
        end
        resp_sign_ok?(doc) ? doc : nil
      end

    end
  end
end
