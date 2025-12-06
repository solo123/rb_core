# frozen_string_literal: true

module Ns
  class Response
    class Ztfzout

      # STATUSES = {
      #   'C000000000' => 'SUCCESS',
      #   'W000000000' => 'USERPAYING',
      # }

      before_create do |s|
        next unless resp_body.present?
        resp = pay_route.decrypt(resp_body)
        doc = Json(resp)
        s[:sign_ok] = pay_route.verify(resp[resp.index('{"head":')...resp.index(',"sign":')], doc[:message][:sign])
        data = doc.merge(doc[:message][:data][:head]).merge(doc[:message][:data][:body])
        s[:sign] = doc[:message][:sign] if s.short_class_name.in?(['PayOrderNotified', 'RefundOrderNotified']) # 通知才去重
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", data
        s.merge! data
      end

      def po_update
        pay_order.update({
          bank_type: self[:banktype],
          out_trade_id: self[:chlOrderId]
        })
      end

      def err_msg
        message[:data][:head][:respmsg]
      end

      def uniformed
        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
