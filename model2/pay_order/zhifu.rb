# frozen_string_literal: true

module Ns
  class PayOrder
    class Zhifu < self
      # 智付通道
      field :attach, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      def notify_ack
        'SUCCESS'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.scan
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.jsapi
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      # 对应到上游的业务类型
      SERVICE_TYPE = {
        'wechat.scan'     => 'receipt_code_pay',
        'wechat.jsapi'    => 'wxpub_pay',
        'wechat.jsminipg' => 'wxapplet_pay',
        'alipay.scan'     => 'receipt_code_pay',
        'alipay.jsapi'    => 'alipub_pay',
      }

      ServiceUrl = {
        pay: 'https://api.dinpay.com/gateway/api/pay',
        pay_query: 'https://query.dinpay.com/query',
        refund: 'https://api.dinpay.com/gateway/api/refundRepeat',
        refund_query: 'https://query.dinpay.com/query',
      }

      def _forward_for(m, opts)
        AsyncHttp.form_post(ServiceUrl[m], body: transform_signed_for(m, opts)).notify(self)
        comm_callback(m, opts)
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        doc = {
            service_type: SERVICE_TYPE[pay_type],
            merchant_code: pr_info[:sp_mch_id],
            sub_merchant_code: pr_info[:channel_mch_id],
            interface_version: 'V3.1',
            input_charset: 'UTF-8',
            client_ip: '119.23.228.201',
            order_no: id,
            order_time: created_at.strftime('%F %T'),
            order_amount: total_fee.to_yuan,
            product_name: body.gsub('：', '-'), # 不支持中文冒号
            notify_url: Url_V2_Notifies.url_for(self),
            # sub_appid: '',
            # user_id: '',
        }
        if jsapi_pay? || jsminipg_pay?
          doc.merge!({
            sub_appid: sub_appid,
            user_id: sub_openid
          })
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        # 注意 智付不支持此种方式，暂时不可以用我们的appid
        if self.try(:openid)
          doc.merge!({
            user_id: openid,
            # sub_appid: self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'
          })
        end
        # 统一传buyer_id
        if self.try(:buyer_id)
          doc.merge!({
            user_id: buyer_id,
            sub_appid: self.try(:appid) ? appid : '2016101502183655'
          })
        end
        doc
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        {
          service_type: 'single_trade_query',
          merchant_code: pr_info[:sp_mch_id],
          interface_version: 'V3.6',
          order_no: id,
        }
      end

      def doc_for_pay_close(opts)
        {}
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        {}
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        # self_refund_id = rand(10000..99999).to_s
        # ro.update(self_refund_id: self_refund_id)
        {
          merchant_code: pr_info[:sp_mch_id],
          interface_version: 'V3.0',
          input_charset: 'UTF-8',
          merchant_order_id: id,
          order_no: self[:ch_trade_id],
          refund_amount: ro[:refund_fee].to_yuan,
          refund_serial_no: ro.id,
        }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          service_type: 'repeat_refund_query',
          merchant_code: pr_info[:sp_mch_id],
          interface_version: 'V3.6',
          order_no: id,
          refund_serial_no: ro.id,
          trade_no: self[:ch_trade_id],
        }
      end

    end
  end
end


