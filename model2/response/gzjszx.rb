# frozen_string_literal: true

module Ns
  class Response
    class Gzjszx

      before_create do |s|
        next unless resp_body.present?
        content = Json(resp_body)
        s[:sign_ok] = true
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", resp_body
        s.merge! content
      end

      def po_update
      end

      def err_msg
        [self[:code], self[:msg], self[:errorCode], self[:errorMsg]].compact_blank.join(',')
      end

      def uniformed
        if self[:code].present? && self[:code] != 0
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
