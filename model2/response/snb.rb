# frozen_string_literal: true

module Ns
  class Response
    class Snb

      before_create do |s|
        next unless resp_body.present?
        data = resp_body.auto_parsed!
        if data[:respCode] == '00000000'
          body = Json(pay_route.decrypt(data))
          s[:sign_ok] = pay_route.verify(data, body)
          doc = data.merge(body)
        else
          # 有错误的情况
          # 关闭订单时没有body，不需要解密和验签
          doc = data
        end
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc
      end

      def err_msg
        [self[:respCode], self[:respMsg]].compact_blank.join(',')
      end

      def uniformed

        if respCode != '00000000'
          { code: 600, msg: err_msg }
        else
          data = _uniformed&.compact

          if data.present? && data[:code] == 600
            return data
          end

          { code: 0, msg: err_msg, data: data }.compact
        end

      end

    end
  end
end
