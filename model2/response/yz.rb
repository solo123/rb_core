# frozen_string_literal: true

module Ns
  class Response
    class Yz

      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        if doc[:code] == 0 || doc[:event] == 'TradeNotify'
          s[:sign_ok] = PayRoute::Yz.verify(doc[:content], doc[:signature])
          doc.merge!(Json(PayRoute::Yz.decrypt(doc[:content])))
          doc.merge!(sign: doc[:signature]) if doc[:event] == 'TradeNotify' # 通知部分做去重处理
        end
        TradeLog.log (s[:pay_order_id] || doc[:pay_order_id]), "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc
      end

      def err_msg
        self.try(:msg)
      end

      def uniformed
        if (self[:code] != 0 || self[:msg]) && !self[:event].in?(['ArrayNotify', 'TradeNotify'])
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact

      end

    end
  end
end
