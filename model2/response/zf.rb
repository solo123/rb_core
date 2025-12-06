# frozen_string_literal: true

module Ns
  class Response
    class Zf

      RENAME_DICT = {
        merOrderNo: 'pay_order_id',
        plaOrderNo: 'ch_trade_id'
      }

      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        s[:sign_ok] = pay_route.sign_ok?(doc)
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc.rename_keys(RENAME_DICT)
      end

      def po_update
        po_data = {
          out_trade_id: self.try(:outOrderNo),
          ch_trade_id: self.try(:ch_trade_id),
          bank_type: self.try(:bankType)
        }.compact

        if pay_order.pay_type_wechat?
          po_data.merge!(openid: buyerId)
        else
          po_data.merge!(buyer_id: buyerId)
        end

        pay_order.update(po_data)
      end

      def err_msg
        msg
      end

      def uniformed

        if self.try(:code) && code != '00'
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact

      end

    end
  end
end
