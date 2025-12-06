#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Alipay < self

      IsvId       = '2088702700560993' ##pay_route[:sp_pid],
      AlipayAppId = '2016101502183655'  #pay_route[:sp_appid],

      def notify_ack
        'success'
      end

      PAY_TYPE = {
        'alipay.micro' => 'alipay.trade.pay',
        'alipay.scan' => 'alipay.trade.precreate'
      }
      validates_inclusion_of :pay_type, in: PAY_TYPE

      TargetUrl = 'https://openapi.alipay.com/gateway.do'

      def _comm_doc(biz_content, addon = {})
        {
          app_id:         AlipayAppId, #pay_route[:sp_appid],
          # method:         PAY_TYPE[self[:pay_type]],
          charset:        'utf-8',
          sign_type:      'RSA',
          timestamp:      Time.current.strftime('%F %T'),
          version:        '1.0',
          # notify_url:     Url_V2_Notifies.url_for(self),
          app_auth_token: pay_route[:channel_key],  #201807BB809f7612823341ac8a4c9ddbfba97C20
          biz_content:    biz_content.compact_blank.to_json
        } + addon
      end

      def _forward_for(m, opts)
        AsyncHttp.form_post(TargetUrl, body: transform_signed_for(m, opts)).notify(self)
        comm_callback(m, opts)
      end

      FLIST = %i[auth_code subject buyer_id store_id]
      def doc_for_pay(_opts)
        #warn：
        # headers: {'content-type': 'application/x-www-form-urlencoded; charset=utf-8'}
        # :biz_content => "{\"out_trade_no\":\"a002\",\"total_amount\":1.35,\"subject\":\"订单标题\",\"sub_merchant\":{\"merchant_id\":\"16539295716\"}}"
        # extend_params = {
        #   sys_service_provider_id: ISV_ID，
        #   hb_fq_num: self[:hb_fq_num],
        #   hb_fq_seller_percent: self[:hb_fq_seller_percent]
        # }

        #pay_route[:sp_pid]
        extend_params = {sys_service_provider_id: IsvId} + slice(:hb_fq_num, :hb_fq_seller_percent)

        biz_content = {
          out_trade_no: id,
          subject: self[:body],
          total_amount: self[:total_fee].to_d / 100,
          # sub_merchant: {merchant_id: pay_route[:channel_mch_id]},
          scene: self[:scene] || 'bar_code',
          timeout_express: time_expire ? (((time_expire.to_i - created_at.to_i) / 60).to_s + 'm') : nil
        } + self.slice(*FLIST) + {extend_params: extend_params.compact}

        _comm_doc(biz_content, method: PAY_TYPE[pay_type], notify_url: Url_V2_Notifies.url_for(self))
      end

      def doc_for_pay_query(_opts)
        biz_content = {
          out_trade_no: id
        }
        _comm_doc(biz_content, method: 'alipay.trade.query')
      end

      def doc_for_pay_close(_opts)
        biz_content = {
          out_trade_no: id
        }
        _comm_doc(biz_content, method: 'alipay.trade.close')
      end

      def doc_for_pay_reverse(_opts)
        biz_content = {
          out_trade_no: id
        }
        _comm_doc(biz_content, method: 'alipay.trade.cancel')
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        biz_content = {
          out_trade_no: id,
          refund_amount: ro.refund_fee.to_d / 100,
          refund_reason: ro[:refund_desc],
          out_request_no: ro.id
        }
        _comm_doc(biz_content, method: 'alipay.trade.refund')
      end

      def doc_for_refund_query(opts)
        biz_content = {
          out_trade_no: id,
          out_request_no: opts[:refund_order].id
        }
        _comm_doc(biz_content, method: 'alipay.trade.fastpay.refund.query')
      end



    end
  end
end
