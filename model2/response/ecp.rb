# frozen_string_literal: true

module Ns
  class Response
    class Ecp

      before_create do |s|
        next unless resp_body.present?
        data = resp_body.auto_parsed!
        if data[:respStatus] == 'S' && data[:body]
          body = pay_route.decrypt(data[:body])
          doc = data.merge(Json(body))
          s[:sign_ok] = pay_route.verify(data[:sgntr], body)
        else
          # 有错误的情况
          # 关闭订单时没有body，不需要解密和验签
          doc = data
        end
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc
      end

      def err_msg
        respDesc
      end

      def uniformed

        if respStatus != 'S'
          # gateReturnCode存在，则说明有错
          { code: 600, msg: respDesc }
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
