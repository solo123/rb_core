#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class CiticAli < self

      PAY_TYPE = {
          'alipay.micro' => 'alipay.trade.pay',
          'alipay.scan' => 'alipay.trade.precreate'
      }

      TargetUrl = 'https://openapi.alipay.com/gateway.do'
      # CONF = {
      #   app_auth_token: '201611BB381c6d470b204e85bfb4994a25aa6X22',
      #   appid: '2016101502183655',
      # }

      def _comm_doc(biz_content)
        {
            app_id: pay_route[:sp_appid],
            method: PAY_TYPE[self[:pay_type]],
            charset: 'utf-8',
            sign_type: 'RSA2',
            timestamp: Time.current.strftime('%F %T'),
            version: '1.0',
            notify_url: gw_notify_url,
            app_auth_token: pay_route[:sp_app_auth_token],
            biz_content: biz_content.compact_blank.to_json
        }.compact_blank
      end


      def doc_for_pay
        #warn：
        # headers: {'content-type': 'application/x-www-form-urlencoded; charset=utf-8'}
        # :biz_content => "{\"out_trade_no\":\"a002\",\"total_amount\":1.35,\"subject\":\"订单标题\",\"sub_merchant\":{\"merchant_id\":\"16539295716\"}}"

        flist = %i[
            auth_code subject buyer_id body store_id
        ]

        biz_content = {
            out_trade_no: id,
            total_amount: self[:total_fee].to_f / 100,
            sub_merchant: {merchant_id: pay_route[:channel_mch_id]},
            scene: self[:scene] || 'bar_code'
        }.merge(self.as_document.slice(*flist))

        channel_info = {sys_service_provider_id: '2088702700560993'}
        biz_content.merge!(extend_params: channel_info)

        _comm_doc(biz_content)
      end

      def doc_for_query
        biz_content = {
            out_trade_no: id
        }

        u = {
            app_id: pay_route[:sp_appid],
            method: 'alipay.trade.query',
            charset: 'utf-8',
            sign_type: 'RSA',
            timestamp: Time.current.strftime('%Y-%m-%d %H:%M:%S'),
            version: '1.0',
            app_auth_token: pay_route[:sp_app_auth_token],
            biz_content: biz_content.compact_blank.to_json
        }.compact_blank
        #puts "uis #{u}"
        return u
      end

      def doc_for_close
        biz_content = {
            out_trade_no: id
        }

       u = {
            app_id: pay_route[:sp_appid],
            method: 'alipay.trade.close',
            charset: 'utf-8',
            sign_type: 'RSA',
            timestamp: Time.current.strftime('%Y-%m-%d %H:%M:%S'),
            version: '1.0',
            app_auth_token: pay_route[:sp_app_auth_token],
            biz_content: biz_content.compact_blank.to_json
        }.compact_blank
        return u
      end

      def doc_from_close_resp(resp_doc)
        r = resp_doc[:alipay_trade_close_response]
        u ={
            code: r[:code] == '10000' ? 0 : 600,
            msg: r[:sub_msg]
        }
        if r[:sub_code] == "ACQ.TRADE_STATUS_ERROR"
          u[:msg] = "order_already_closed"
        end
        return u
      end

      def doc_for_refund(refund_order)
        biz_content = {
            out_trade_no: id,
            refund_amount: refund_order.refund_fee.to_f / 100,
            refund_reason: refund_order[:refund_reason],
            out_request_no: refund_order.id
        }

        {
            app_id: pay_route[:sp_appid],
            method: 'alipay.trade.refund',
            charset: 'utf-8',
            sign_type: 'RSA',
            timestamp: Time.current.strftime('%Y-%m-%d %H:%M:%S'),
            version: '1.0',
            app_auth_token: pay_route[:sp_app_auth_token],
            biz_content: biz_content.compact_blank.to_json
        }.compact_blank
      end


      def doc_for_refund_query(refund_order)
        biz_content = {
            out_trade_no: id,
            out_request_no: refund_order.id
        }

        u = {
            app_id: pay_route[:sp_appid],
            method: 'alipay.trade.fastpay.refund.query',
            charset: 'utf-8',
            sign_type: 'RSA',
            timestamp: Time.current.strftime('%Y-%m-%d %H:%M:%S'),
            version: '1.0',
            app_auth_token: pay_route[:sp_app_auth_token],
            biz_content: biz_content.compact_blank.to_json
        }.compact_blank
        #puts "u is #{u}"
        return u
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


      def doc_from_refund_query_resp(resp_doc_raw, refund_order)
        resp_doc = resp_doc_raw[:alipay_trade_fastpay_refund_query_response]
        #puts "resp doc is #{resp_doc_raw}"
        doc = {
            code: resp_doc[:code] == "10000" ? 0 : 600,
            msg: resp_doc[:msg]
        }
        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        if doc[:code] == 0 && resp_doc[:refund_amount]
          doc[:data] = {
              refund_status: 0
          }
        else
          doc[:data] = {
              refund_status: 1
          }
        end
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
          refund_order.update ch_refund_id: resp_doc[:refund_id], ch_trans_id: resp_doc[:transaction_id], status: 1
        else
          refund_order.update status: -1
        end
        doc.merge!(debug_doc: resp_doc)
      end

      def doc_from_refund_resp(resp_doc, refund_order)
        r = resp_doc[:alipay_trade_refund_response]
        u = {
            code: r[:code] == '10000' ? 0 : 600,
            msg: resp_doc.values_at('msg', 'sub_code', 'sub_msg').join(','),
        }

        if u[:code] == 0
          u[:msg] = "SUCCESS"
        end
       # puts "r is #{r}"
        if r[:sub_code] == "ACQ.REASON_TRADE_REFUND_FEE_ERR"
          u[:msg] = "refund_fee is invalid"
        end
        return u
      end

    end
  end
end
