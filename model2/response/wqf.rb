# frozen_string_literal: true

module Ns
  class Response
    class Wqf

      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        # if doc[:error].blank?
        #   s[:sign_ok] = pay_route.verify(doc)
        # end
        doc = doc.merge(doc[:event_content]) if s === PayOrderNotified
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc.rename_keys(sign: :wqf_sign) # 换一下key，允许重复记录，避免报错
      end

      STATUSES = {
        'PROCESSING' => 'PROCESSING',
        'BANK_ACCEPTED' => 'PROCESSING',
        'SUCCEEDED' => 'SUCCESS',
        'FAILED' => 'FAIL',
        'CLOSED' => 'CLOSED',
        'REVOKED' => 'REVOKED',
      }

      def po_update
        data = {
          out_trade_id: self[:payment_id],
        }.compact_blank
        pay_order.update(data)
      end

      def err_msg
        if self[:error].present?
          [self[:error][:code], self[:error][:desc]].compact_blank.join(',')
        else
          '处理成功'
        end
      end

      def uniformed
        if self[:error].present?
          return { code: 600, msg: err_msg }
        end

        data = _uniformed&.compact
        return data if data.present? && data[:code] == 600
        { code: 0, msg: err_msg, data: data }.compact
      end

    end
  end
end
