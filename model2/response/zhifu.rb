# frozen_string_literal: true

module Ns
  class Response
    class Zhifu

      before_create do |s|
        next unless resp_body.present?
        if s._type == 'Ns::Response::Zhifu::PayOrderNotified'
          doc = resp_body.auto_parsed!
          resp = doc
          s[:sign_ok] = pay_route.verify(doc)
        else
          doc = Hash.from_xml(resp_body).deep_symbolize_keys
          resp = doc[:dinpay][:response]
          if resp[:is_success] == 'T' && resp[:sign].present?
            s[:sign_ok] = pay_route.verify(resp)
          end
        end
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! resp.rename_keys(sign: :zhifu_sign) # 换一下key，允许重复记录，避免报错
      end

      TRADE_STATUSES = {
        'SUCCESS' => 'SUCCESS',
        'UNPAY' => 'USERPAYING',
        'USERPAYING' => 'USERPAYING',
        'REVOKED' => 'REFUND',
        'REFUNDING' => 'REFUND',
        'REFUNDED' => 'REFUND',
      }

      def po_update
        data = {
          ch_trade_id: (self[:trade].present? ? self[:trade][:trade_no] : self[:trade_no]),
          # out_trade_id: self[:chn_transaction_id]
        }.compact_blank
        # data.merge!(openid: self[:sub_openid]) if pay_order.pay_type_wechat? && self[:sub_openid]
        # data.merge!(buyer_id: (self[:buyer_id].presence || self[:sub_openid])) if pay_order.pay_type_alipay? && self[:buyer_id]
        pay_order.update(data)
      end

      def err_msg
        [self[:error_code], self[:error_msg], self[:retCode], self[:retMsg], self[:result_desc]].compact_blank.join(',')
      end

      def uniformed
        if self[:_type] == 'Ns::Response::Zhifu::PayQuery' && self.pay_order.scan_pay? && self[:error_code] == 'TRADE_NOT_EXIST'
          state = 'USERPAYING'
          data = _trade_state_info(state)
          data = comm_resp_info + data
          return { code: 0, msg: 'SUCCESS', data: data }.compact
        end

        if self[:_type] != 'Ns::Response::Zhifu::PayOrderNotified' && self[:is_success] != 'T'
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
