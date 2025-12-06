#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Bjrcb < self

      PAY_TYPE = {
          'wechat.scan' => 'WECHAT_SCANNED',
          'wechat.jsapi' => 'WECHAT_UNIFIEDORDER',
          'wechat.jsurl' => 'WECHAT_WEBPAY',
          'wechat.micro' => 'WECHAT_MICRO',
          "wechat.app" => "WECHAT_APP",
          # 'alipay.pay'    => 'unified.trade.micropay',
          # 'alipay.jsapi'  => 'pay.alipay.jspay',
          'alipay.micro' => 'ALIPAY_MICRO',
          'alipay.scan' => 'ALIPAY_SCANNED'
          # 'qq.jsapi'      => 'pay.tenpay.jspay',
          # 'qq.scan'       => 'pay.tenpay.native',
          # 'qq.micro'      => 'unified.trade.micropay',
          # 'unified.micro' => 'unified.trade.micropay'
      }

      TRADE_TYPE = {
          'wechat.app' => "APP",
          'wechat.jsapi' => "JSAPI"
      }

      #TargetUrl = 'http://brcb.pufubao.net/gateway'
      TargetUrl = 'http://bjrcb-pay.xianyizu.com/gateway'
      #TargetUrl = 'http://www.brcb-sandbox.sunfund.com/gateway'

      def doc_for_pay
        flist = %i[
          body subject total_fee auth_code sub_openid buyer_id device_info scene callback_url
          spbill_create_ip limit_pay store_id is_minipg
        ]

        extra_doc = {
            service_type: PAY_TYPE[self[:pay_type]],
            appid: self[:sub_appid],
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id,
            notify_url: gw_notify_url,
            scene: self[:scene] || 'bar_code'
        }

        if self[:pay_type] == "wechat.app" || self[:pay_type] == "wechat.jsapi"
          extra_doc.merge!(trade_type: TRADE_TYPE[self[:pay_type]], openid: self[:sub_openid])
        end

        if self[:pay_type] == "wechat.jsapi"
          extra_doc.merge!(is_self_pay: 'Y')
        end

        self.as_document.slice(*flist).merge(extra_doc)
      end


      def doc_for_query
        {
            service_type: self[:pay_type]['wechat'] ? 'WECHAT_ORDERQUERY' : 'ALIPAY_ORDERQUERY',
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id
            #out_trade_no: "5a320f55fd4eb068a2542d79"
        }
      end

      def doc_for_refund(refund_order)
        {
            service_type: self[:pay_type]['wechat'] ? 'WECHAT_REFUND' : 'ALIPAY_REFUND',
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id,
            out_refund_no: refund_order.id,
            # total_fee:     self.total_fee,
            refund_fee: refund_order.refund_fee,
            attach: refund_order[:refund_reason]
        }
      end

      def doc_for_close
        {
            service_type: self[:pay_type]['wechat'] ? 'WECHAT_CLOSEORDER' : 'ALIPAY_REVERSEORDER',
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id
        }
      end

      def doc_from_close_resp(resp_doc)
        doc = {
            code: resp_doc[:return_code] == 'SUCCESS' || resp_doc[:reverse_id] ? 0 : 600,
            msg: resp_doc[:return_msg]
        }

        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        if resp_doc[:result_code] == 'SUCCESS' || resp_doc[:reverse_id]
          doc[:data] = {
              close_status: 0
          }
        end
        doc
      end


      def doc_for_refund_query(refund_order)
        {
            service_type: self[:pay_type]['wechat'] ? 'WECHAT_REFUNDQUERY' : 'ALIPAY_REFUNDQUERY',
            mch_id: pay_route.channel_mch_id,
            out_refund_no: refund_order.id,
            # total_fee:     self.total_fee,
        }
      end


      def translate_refund_query_doc(resp_doc, refund_order)
        doc = doc_from_refund_query_resp(resp_doc, refund_order)

        if doc[:code] == 0
          doc[:data] ||= {}
          doc[:data].merge!(
              **basic_info,
              refund_id: refund_order.id,
              **refund_order.slice(:mch_refund_id, :refund_fee)
          )

          if resp_doc[:refund_status_0] == "SUCCESS"
            doc[:data].merge!(
                refund_status: 0
            )
          end

        end

        #puts "doc here is #{doc}"

        doc.merge!(debug_doc: resp_doc)
      end


      def doc_from_refund_query_resp(resp_doc, refund_order)
        doc = {
            code: resp_doc[:return_code] == 'SUCCESS' ? 0 : 600,
            msg: resp_doc[:return_msg]
        }
        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        if doc[:code] == 0
          doc[:data] = {
              refund_status: 0
          }
        end
        doc
      end

      def doc_from_refund_resp(resp_doc, refund_order)
        {
            code: resp_doc[:return_code] == 'SUCCESS' ? 0 : 600,
            msg: resp_doc.values_at(:return_msg, :err_code, :err_code_des).join(',')
        }
      end

    end
  end
end
