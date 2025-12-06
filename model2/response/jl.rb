# frozen_string_literal: true

module Ns
  class Response
    class Jl

      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        if doc[:ret_code] == '00'
          s[:sign_ok] = pay_route.verify(doc)
        end
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc.rename_keys(sign: :jl_sign) # 换一下key，允许重复记录，避免报错
      end

      STATUSES = {
        '1' => 'USERPAYING',
        '2' => 'SUCCESS',
        '3' => 'FAIL',
        '4' => 'REFUND',
        '5' => 'REFUND',
      }

      def po_update
        data = {
          ch_trade_id: self[:transaction_id],
          out_trade_id: self[:chn_transaction_id]
        }.compact_blank
        data.merge!(openid: self[:sub_openid]) if pay_order.pay_type_wechat? && self[:sub_openid]
        data.merge!(buyer_id: (self[:buyer_id].presence || self[:sub_openid])) if pay_order.pay_type_alipay? && self[:buyer_id]
        pay_order.update(data)
      end

      def err_msg
        [self[:ret_code], self[:ret_msg]].compact_blank.join(',')
      end

      def uniformed
        if self[:ret_code] != '00'
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
