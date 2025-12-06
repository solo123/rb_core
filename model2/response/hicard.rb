# frozen_string_literal: true

module Ns
  class Response
    class Hicard

      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        s[:sign_ok] = pay_route.verify(doc)
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc
      end

      # def po_update
      #   data = {
      #     ch_trade_id: self[:trxid],
      #     out_trade_id: self[:chnltrxid]
      #   }.compact_blank
      #   data.merge!(openid: acct) if pay_order.pay_type_wechat? && self[:acct]
      #   data.merge!(buyer_id: acct) if pay_order.pay_type_alipay? && self[:acct]
      #   pay_order.update(data)
      # end

      def err_msg
        [self[:respCode], self[:respMsg]].compact_blank.join(',')
      end

      def uniformed
        if !self[:respCode].in?(['00', '99'])
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
