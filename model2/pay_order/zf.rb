# frozen_string_literal: true

module Ns
  class PayOrder
    class Zf < self
      # 中付通道
      field :attach, type: String
      field :time_expire, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      def notify_ack
        '00'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.scan
        wechat.micro
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      # 对应到上游的接口类型 => 建行通道保存 TXCODE 代号就行
      TRADE_TYPE = {
        'wechat.scan'     => 'trade.scanPay',
        'wechat.micro'    => 'trade.microPay',
        'wechat.jsapi'    => 'trade.jsPay',
        'wechat.jsminipg' => 'trade.jsPay',
        'alipay.scan'     => 'trade.scanPay',
        'alipay.micro'    => 'trade.microPay',
      }

      # 主地址
      # 具体的 pay_type 对应的地址
      # URL = {
      #   pay:          'http://gate.qtopay.cn/converge/native/service',
      #   pay_query:    'http://gate.qtopay.cn/converge/native/service',
      #   refund:       'http://gate.qtopay.cn/converge/native/service',
      #   refund_query: 'http://gate.qtopay.cn/converge/native/service'
      # }

      # def url_for(m)
      #   URL[m]
      # end

      ServiceUrl = 'http://gate.qtopay.cn/converge/native/service'

      # CONN_OPTS = {
      #   ssl: {
      #     private_key_file: 'cert2/wechat/apiclient_key.pem',
      #     cert_chain_file:  'cert2/wechat/apiclient_cert.pem',
      #     verify_peer:      false
      #   }
      # }
      def _forward_for(m, opts)
        AsyncHttp.json_post(ServiceUrl, body: transform_signed_for(m, opts)).notify(self)
        comm_callback(m, opts)
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        doc = {
          version: '1.0.0',
          service: TRADE_TYPE[pay_type],
          companyNo: pr_info[:sp_mch_id],
          customerNo: pr_info[:channel_mch_id],
          payType: pay_type_wechat? ? 'WECHAT' : 'ALIPAY',
          merOrderNo: id,
          amount: total_fee.to_s,
          subject: body,
          notifyUrl: Url_V2_Notifies.url_for(self),
          # 以下为选填内容
          realIp: self.try(:spbill_create_ip),
          operatorId: self.try(:op_user_id),
          storeId: self.try(:store_id),
          terminalId: self.try(:device_info),
          timeExpire: time_expire ? ((time_expire.to_i - created_at.to_i) / 60).to_s : nil
        }
        if micro_pay?
          doc.merge!({
            authCode: auth_code
          })
        end
        if jsapi_pay? || jsminipg_pay?
          doc.merge!({
            userId: sub_openid,
            subAppid: sub_appid
          })
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid
        if self.try(:openid)
          doc.merge!({
            userId: openid,
            subAppid: self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'
          })
        end

        doc
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        {
          version: '1.0.0',
          service: 'trade.query',
          companyNo: pr_info[:sp_mch_id],
          customerNo: pr_info[:channel_mch_id],
          merOrderNo: id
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
        ro.update(refund_fee: total_fee)
        pr_info = pay_route.basic_info
        {
          version: '1.0.0',
          service: 'trade.refund',
          companyNo: pr_info[:sp_mch_id],
          customerNo: pr_info[:channel_mch_id],
          merOrderNo: id,
          refundMerOrderNo: ro.id
        }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          version: '1.0.0',
          service: 'trade.refund.query',
          companyNo: pr_info[:sp_mch_id],
          customerNo: pr_info[:channel_mch_id],
          merOrderNo: ro.id,
        }
      end

    end
  end
end


