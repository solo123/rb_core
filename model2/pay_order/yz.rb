# frozen_string_literal: true

module Ns
  class PayOrder
    class Yz < self
      # 中投科信
      field :sub_appid, type: String
      field :sub_openid, type: String

      def notify_ack
        'SUCCESS'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.scan
        wechat.micro
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
        bank_card.init
        bank_card.credit
        bank_card.deposit
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      PayTypeIds = {
        'wechat.scan'     => '1003',
        'wechat.micro'    => '',
        'wechat.jsapi'    => '1003',
        'wechat.jsminipg' => '1003',
        'alipay.scan'     => '1004',
        'alipay.micro'    => ''
      }

      # 主地址
      TargetUrl = 'https://api2.plutuspay.com/open'

      URL = {
        scan:         '/preCreate',
        micro:        '/v2/pay',
        jsapi:        '/jsPay',
        jsminipg:     '/jsPay',
        pay_query:    '/queryTrade',
        pay_reverse:  '/v2/reverse',
        refund:       '/v2/refund',
        refund_query: '/queryTrade'
      }

      def url_for(m)
        return '/v2/query' if m == :pay_query && !bank_card? # 非刷卡查询走v2
        if URL[m]
          TargetUrl + URL[m]
        else
          TargetUrl + URL[pay_type.split('.')[1].to_sym]
        end
      end

      # 请求上游
      def _forward_for(m, opts)
        AsyncHttp.json_post(url_for(m), body: transform_signed_for(m, opts)).notify(self)
        comm_callback(m, opts)
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        data = {
          sn: pr_info[:channel_mch_id],
          payTypeId: PayTypeIds[pay_type], # 1003微信、1004支付宝
          remark: body,
          authCode: (micro_pay? ? auth_code : nil),
          notifyUrl: (micro_pay? ? nil : Url_V2_Notifies.url_for(self))
        }
        if micro_pay?
          data.merge!(
            outTradeId: id,
            tradeAmount: total_fee.to_s # v2版本参数
          )
        else
          data.merge!(
            outTransId: id,
            amount: (self[:total_fee].to_d / 100).to_s # v2版本参数
          )
        end
        if jsapi_pay? || jsminipg_pay?
          data.merge!({
            appId: sub_appid,
            openId: sub_openid
          })
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        if self.try(:openid)
          data.merge!({
            openId: openid,
            appId: self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'
          })
        end
        data
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        if bank_card?
          # v1
          {
            outTransId: id
          }
        else
          # v2
          {
            sn: pr_info[:channel_mch_id],
            outTradeId: id,
          }
        end
      end

      def doc_for_pay_close(opts)
        {}
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        pr_info = pay_route.basic_info
        {
          sn: pr_info[:channel_mch_id],
          outTradeId: id,
        }
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          sn: pr_info[:channel_mch_id],
          tradeId: self[:ch_trade_id],
          outRefundId: ro.id,
          refundAmount: ro[:refund_fee].to_s
        }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        # pr_info = pay_route.basic_info
        {
          # sn: pr_info[:channel_mch_id],
          # outRefundId: ro.id
          outTransId: ro.id
        }
      end

    end
  end
end


