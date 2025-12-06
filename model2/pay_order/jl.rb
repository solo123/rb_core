# frozen_string_literal: true

module Ns
  class PayOrder
    class Jl < self
      # 嘉联
      field :spbill_create_ip, type: String
      field :attach, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String
      field :buyer_logon_id, type: String
      field :buyer_id, type: String

      def notify_ack
        'success'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.micro
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
        alipay.jsapi
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      # 主地址
      TargetUrl = 'https://qrcode.jlpay.com/api/pay'

      URL = {
        pay:          '/qrcodepay',
        pay_micro:    '/micropay',
        wechat_jsapi: '/officialpay',
        alipay_jsapi: '/waph5pay',
        pay_query:    '/chnquery',
        pay_close:    '/cancel',
        pay_reverse:  '/cancel',
        refund:       '/refund',
        refund_query: '/query',
      }

      def url_for(m)
        if m == :pay
          if micro_pay?
            TargetUrl + URL[:pay_micro]
          elsif pay_type == 'alipay.jsapi'
            TargetUrl + URL[:alipay_jsapi]
          elsif pay_type.in?(['wechat.jsapi', 'wechat.jsminipg'])
            TargetUrl + URL[:wechat_jsapi]
          else
            TargetUrl + URL[:pay]
          end
        else
          TargetUrl + URL[m]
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
          org_code: pr_info[:sp_mch_id],
          mch_id: pr_info[:channel_mch_id],
          nonce_str: nonce_str,
          pay_type: pay_type_wechat? ? 'wxpay' : 'alipay',
          # open_id: 'oxxTH0mRT9d1Bs43TZvrx-D2K1eE',
          # sub_appid: 'wx9a4537af5fe911db',
          out_trade_no: id,
          body: body.presence || 'body',
          attach: attach.presence || 'attach',
          total_fee: total_fee.to_s,
          mch_create_ip: (spbill_create_ip.presence || '39.108.143.2'),
          # payment_valid_time: '5', # 有效期，单位：分钟，默认20
          notify_url: (micro_pay? ? nil : Url_V2_Notifies.url_for(self)),
          authcode: (micro_pay? ? auth_code : nil),
        }
        if jsapi_pay? || jsurl_pay? || jsminipg_pay?
          if pay_type_wechat?
            data.merge!({
              sub_appid: sub_appid,
              open_id: sub_openid
            })
          else
            data.merge!({
              buyer_logon_id: buyer_logon_id,
              buyer_id: buyer_id,
            })
          end
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        # 注意 嘉联不支持此种方式，暂时不可以用我们的appid，所以appid直接不传，后期如果有支持了，再改造
        if self.try(:openid)
          data.merge!({
            open_id: openid,
            # sub_appid: self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'
          })
        end
        data.compact_blank
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        {
          org_code: pr_info[:sp_mch_id],
          mch_id: pr_info[:channel_mch_id],
          nonce_str: nonce_str,
          out_trade_no: id,
        }
      end

      def doc_for_pay_close(opts)
        pr_info = pay_route.basic_info
        {
          org_code: pr_info[:sp_mch_id],
          mch_id: pr_info[:channel_mch_id],
          nonce_str: nonce_str,
          out_trade_no: SecureRandom.hex(12),
          ori_out_trade_no: id,
          mch_create_ip: (spbill_create_ip.presence || '39.108.143.2'),
        }
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        pr_info = pay_route.basic_info
        {
          org_code: pr_info[:sp_mch_id],
          mch_id: pr_info[:channel_mch_id],
          nonce_str: nonce_str,
          out_trade_no: SecureRandom.hex(12),
          ori_out_trade_no: id,
          mch_create_ip: (spbill_create_ip.presence || '39.108.143.2'),
        }
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          org_code: pr_info[:sp_mch_id],
          mch_id: pr_info[:channel_mch_id],
          nonce_str: nonce_str,
          out_trade_no: ro.id,
          ori_out_trade_no: id,
          total_fee: ro[:refund_fee],
          mch_create_ip: (spbill_create_ip.presence || '39.108.143.2'),
        }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          org_code: pr_info[:sp_mch_id],
          mch_id: pr_info[:channel_mch_id],
          nonce_str: nonce_str,
          out_trade_no: ro.id,
        }
      end

    end
  end
end


