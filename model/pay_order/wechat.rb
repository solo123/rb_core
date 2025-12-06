#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Wechat < self

      PAY_TYPE = {
          'wechat.scan' => 'NATIVE',
          'wechat.jsapi' => 'JSAPI',
          'wechat.micro' => 'MICRO'
      }

      HTTP_HOST = 'https://api.mch.weixin.qq.com'
      TargetUrl = {
          pay: HTTP_HOST + '/pay/unifiedorder',
          micro: HTTP_HOST + '/pay/micropay',
          query: HTTP_HOST + '/pay/orderquery',
          refund: 'https://api.mch.weixin.qq.com/secapi/pay/refund',
          refund_query: 'https://api.mch.weixin.qq.com/pay/refundquery',
          close: 'https://api.mch.weixin.qq.com/pay/closeorder'
      }

      def url_for(act)
        act == :pay && self[:pay_type]['micro'] ? TargetUrl[:micro] : TargetUrl[act]
      end

      def comm_doc
        @comm_doc ||= {
            appid: pay_route[:sp_appid],
            mch_id: pay_route[:sp_mch_id],
            sub_mch_id: pay_route[:channel_mch_id]
        }.compact
      end

      def doc_for_pay
        # data = self#[:data].symbolize_keys
        # m = self.merchant
        flist = %i[
          body total_fee spbill_create_ip auth_code sub_appid
          sub_openid buyer_id device_info product_id is_minipg
        ]

        u = self.as_document.slice(*flist).merge(
            # attach: params[:attach],
            out_trade_no: id,
            # time_start: ts.strftime('%Y%m%d%H%M%S'),
            # time_expire: te.strftime('%Y%m%d%H%M%S'),
            notify_url: (self[:pay_type]['micro'] ? nil : gw_notify_url),
            trade_type: (self[:pay_type]['micro'] ? nil : PAY_TYPE[self[:pay_type]])
        ).merge(comm_doc)
        #puts "u is #{u}"
        return u
      end

      def doc_for_query
        {
            sub_appid: self[:sub_appid],
            out_trade_no: id
        }.merge(comm_doc)
      end

      def doc_for_refund(refund_order)
        {
            out_trade_no: id,
            out_refund_no: refund_order.id,

            total_fee: self.total_fee,
            refund_fee: refund_order[:refund_fee],

            op_user_id: comm_doc[:mch_id]
        }.merge(comm_doc) #add sub_mch_id?
      end

      def doc_for_refund_query(refund_order)

        {
            mch_id: pay_route.channel_mch_id,
            refund_id: refund_order.ch_refund_id
        }.merge(comm_doc) #add sub_mch_id?

      end

      def doc_from_refund_resp(resp_doc, refund_order)
        {
            code: resp_doc[:return_code] == 'SUCCESS' && resp_doc[:result_code] == 'SUCCESS' ? 0 : 600,
            msg: resp_doc.values_at(:return_msg, :err_code, :err_code_des).join(',')
        }
      end


      def doc_for_close
        u =
            {
                out_trade_no: id
            }.merge(comm_doc)
        return u
      end


      def doc_from_close_resp(resp_doc)
        doc = {
            code: resp_doc[:return_code] == 'SUCCESS' ? 0 : 600,
            msg: resp_doc[:return_msg]
        }

        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        if resp_doc[:result_code] == 'SUCCESS'
          doc[:data] = {
              close_status: 0
          }
        else
          doc[:data] = {
              close_status: resp_doc[:result_code]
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
            refund_order.update status: 0
          end

          if resp_doc[:refund_status_0] == "PROCESSING"
            doc[:data].merge!(
                refund_status: 1
            )
          end

        end

        #puts "doc here is #{doc}"

        doc.merge!(debug_doc: resp_doc)
      end

      def doc_from_refund_query_resp(resp_doc, refund_order)
        doc = {
            code: resp_doc[:return_code] == "SUCCESS" ? 0 : 600,
            msg: resp_doc.values_at(:return_msg, :err_code, :err_code_des).join(',')
        }
        return doc unless doc[:code] == 0
        # data = resp_doc.except(:status, :message, :error, :nonce_str, :sign, :charset, :sign_type)
        doc
      end

    end
  end
end
