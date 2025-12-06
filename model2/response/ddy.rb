# frozen_string_literal: true

module Ns
  class Response
    class Ddy

      before_create do |s|
        next unless resp_body.present?
        content = pay_route.format_resp(resp_body)
        s[:sign_ok] = true
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", resp_body
        s.merge! content
      end

      def po_update
        data = {
          ch_trade_id: self[:trans_id],
        }.compact_blank
        pay_order.update(data)
      end

      def err_msg
        [self[:business_code], self[:business_msg]].compact_blank.join(',')
      end

      def uniformed
        if self[:business_code] != 'E_0000'
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
