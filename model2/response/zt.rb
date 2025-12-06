# frozen_string_literal: true

module Ns
  class Response
    class Zt

      # STATUSES = {
      #   'C000000000' => 'SUCCESS',
      #   'W000000000' => 'USERPAYING',
      # }

      before_create do |s|
        next unless resp_body.present?
        if pay_order.quickpay?
          doc = Hash.from_xml(pay_route.decrypt(resp_body)).deep_symbolize_keys
          s[:sign_ok] = pay_route.verify('<data>' + doc[:message][:data].to_multi_xml(false) + '</data>', doc[:message][:sign], true)
        else
          doc = (Json(pay_route.decrypt(resp_body)) rescue Json(resp_body)) # 如果是交易失败，需要直接解析
          s[:sign_ok] = (pay_route.verify(doc[:message][:data][:body], doc[:message][:sign]) rescue true) # 如果是交易失败。body是nil
        end
        data = doc.merge(doc[:message][:data][:head]).merge(doc[:message][:data][:body].to_h)
        s[:sign] = doc[:message][:sign] if doc[:message][:data][:head][:trancode] == '1009' # 通知才去重
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", data
        s.merge! data
      end

      def po_update
        data = {
          bank_type: self[:banktype],
          out_trade_id: self[:chlOrderId]
        }.compact_blank
        data.merge!(openid: self[:subpayuserid]) if pay_order.pay_type_wechat? && self[:subpayuserid]
        data.merge!(buyer_id: self[:subpayuserid]) if pay_order.pay_type_alipay? && self[:subpayuserid]
        pay_order.update(data)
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
