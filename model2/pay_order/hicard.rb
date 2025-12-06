# frozen_string_literal: true

module Ns
  class PayOrder
    class Hicard < self
      # 汇卡
      field :spbill_create_ip, type: String
      field :attach, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      def notify_ack
        'SUCCESS'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      PayTypes = {
        'wechat.jsapi'    => '014',
        'wechat.jsminipg' => '014',
        'alipay.scan'     => '009',
      }

      # 主地址
      TargetUrl = 'http://onlinex.hi-card.cn:28889/hicardpay/order'

      URL = {
        pay:          '/create',
        pay_query:    '/query',
        refund:       '/refund',
        refund_query: '/query'
      }

      def url_for(m)
        TargetUrl + URL[m]
      end

      # 请求上游
      def _forward_for(m, opts)
        AsyncHttp.form_post(url_for(m), body: transform_signed_for(m, opts).to_json).notify(self)
        comm_callback(m, opts)
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        data = {
          version: 'V003',
          organNo: pr_info[:sp_mch_id],
          hicardMerchNo: pr_info[:channel_mch_id],
          payType: PayTypes[pay_type],
          bizType: '814',
          goodsName: body,
          merchOrderNo: id,
          showPage: '0',
          amount: total_fee.to_s,
          transFee: trade_fee.to_s,
          backEndUrl: (micro_pay? ? nil : Url_V2_Notifies.url_for(self)),
          transIP: spbill_create_ip,
          remark: attach,
        }
        data.merge!({ subAppId: sub_appid, openId: sub_openid }) if jsapi_pay? || jsminipg_pay?
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        data.merge!({ subAppId: (self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'), openId: openid }) if self.try(:openid)
        data
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        {
          version: 'V003',
          hicardMerchNo: pr_info[:channel_mch_id],
          merchOrderNo: id,
          organNo: pr_info[:sp_mch_id],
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
        ro.update(refund_fee: total_fee)
        {
          version: 'V003',
          organNo: pr_info[:sp_mch_id],
          hicardMerchNo: pr_info[:channel_mch_id],
          merchOrderNo: ro.id,
          refundMerchOrderNo: id,
          # backEndUrl: '',
          refundMoney: total_fee.to_s,
          remark: ro[:refund_desc],
        }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          version: 'V003',
          hicardMerchNo: pr_info[:channel_mch_id],
          merchOrderNo: ro.id,
          organNo: pr_info[:sp_mch_id],
        }
      end

    end
  end
end
