#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Swiftr < self

      PAY_TYPE = {
          'wechat.scan' => 'pay.weixin.native',
          'wechat.jsapi' => 'pay.weixin.jspay',
          'wechat.jsurl' => 'pay.weixin.jspay',
          'wechat.micro' => 'unified.trade.micropay',
          #'wechat.wap' => 'pay.weixin.wappay',
          'wechat.app' => 'pay.weixin.raw.app',
          #'wechat.app' => 'unified.trade.pay',
          # 'alipay.pay'    => 'unified.trade.micropay',
          'alipay.jsapi' => 'pay.alipay.jspay',
          'alipay.micro' => 'unified.trade.micropay',
          'alipay.scan' => 'pay.alipay.native',
          'qq.jsapi' => 'pay.tenpay.jspay',
          'qq.scan' => 'pay.tenpay.native',
          'qq.micro' => 'unified.trade.micropay'
          # 'unified.micro' => 'unified.trade.micropay'
      }

      TargetUrl = 'https://pay.swiftpass.cn/pay/gateway'

      def doc_for_pay
        puts "DOC POINT 4"
        flist = %i[
            body mch_app_name mch_app_id total_fee auth_code sub_appid sub_openid buyer_id device_info callback_url is_minipg
        ]

        puts "DOC POINT 5"
        extra_doc = {
            service: PAY_TYPE[self[:pay_type]],
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id,
            mch_create_ip: self[:spbill_create_ip],
            notify_url: gw_notify_url,
            limit_credit_pay: self[:limit_pay],
            is_raw: (self[:pay_type] == 'wechat.jsapi' ? 1 : nil),
            op_shop_id: self[:store_id],
            sign_type: "RSA_1_256"
        }

        if self[:pay_type] == "wechat.app"
          extra_doc.merge!(appid: self[:sub_appid])
        end


        # data = {
        #     out_trade_no: "6057113230875088",
        #     nonce_str: "wNzpaD0sN17KI80yBQwINNHfmOIeNqap",
        #     time_expire: "",
        #     mch_create_ip: "127.0.0.1",
        #     sign_type: "RSA_1_256",
        #     total_fee: 1,
        #     notify_url: "http://www.baidu.cn/notify.aspx",
        #     body: "测试购买商品",
        #     version: "1.0",
        #     mch_id: "102532336411",
        #     time_start: "",
        #     attach: "附加信息",
        #     service: "pay.alipay.native"
        # }

        self.as_document.slice(*flist).merge(extra_doc)

      end

      def doc_for_query
        {
            service: 'unified.trade.query',
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id,
            sign_type: "RSA_1_256"
        }
      end

      def doc_for_refund(refund_order)
        {
            service: 'unified.trade.refund',
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id,
            out_refund_no: refund_order.id,
            total_fee: self.total_fee,
            refund_fee: refund_order.refund_fee,
            op_user_id: pay_route.channel_mch_id,
            sign_type: "RSA_1_256"
        }
      end


      def doc_for_close
        {
            service: 'unified.trade.close',
            mch_id: pay_route.channel_mch_id,
            out_trade_no: id.to_s,
            sign_type: "RSA_1_256"
        }

      end

      def doc_for_refund_query(refund_order)

        {
            service: 'unified.trade.refundquery',
            mch_id: pay_route.channel_mch_id,
            refund_id: refund_order.ch_refund_id,
            sign_type: "RSA_1_256"
        }
      end

      def doc_from_refund_resp(resp_doc, refund_order)
        doc = {
            code: resp_doc[:status] == '0' && resp_doc[:result_code] == '0' ? 0 : 600,
            msg: resp_doc.values_at(:message, :err_code, :err_msg).join(',')
        }
        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        doc
      end


      def doc_from_close_resp(resp_doc)
        doc = {
            code: resp_doc[:status] == '0' && resp_doc[:result_code] == '0' ? 0 : 600,
            msg: resp_doc.values_at(:message, :err_code, :err_msg).join(',')
        }
        #puts "resp_doc_is #{resp_doc}"
        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        doc[:data] = {
            close_status: resp_doc[:status]
        }
        doc
      end


      def doc_from_refund_query_resp(resp_doc, refund_order)
        doc = {
            code: resp_doc[:status] == '0' && resp_doc[:result_code] == '0' ? 0 : 600,
            msg: resp_doc.values_at(:message, :err_code, :err_msg).join(',')
        }
        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        doc
      end


      def translate_refund_doc(resp_doc, refund_order)
        doc = doc_from_refund_resp(resp_doc, refund_order)

        if doc[:code] == 0
          doc[:data] ||= {}
          doc[:data].merge!(
              **basic_info,
              refund_id: refund_order.id,
              refund_status: 1,
              **refund_order.slice(:mch_refund_id, :refund_fee)
          )
          #puts "query result is #{resp_doc}"
          refund_order.update ch_refund_id: resp_doc[:refund_id], ch_trans_id: resp_doc[:transaction_id], status: 1
        else
          refund_order.update status: -1
        end
        doc.merge!(debug_doc: resp_doc)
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

          if resp_doc[:refund_status_0] == "PROCESSING"
            doc[:data].merge!(
                refund_status: 1
            )
          end
        end

        doc.merge!(debug_doc: resp_doc)
      end

    end
  end
end
