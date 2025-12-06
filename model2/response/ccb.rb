module Ns
  class Response
    class Ccb

      # def trade_state_info
      #   t = trade_state #|| refund_status
      #   t ||= k if result_code.success?
      #   t ||= err_code if err_code.in? PENDING_CODES
      #   _trade_state_info(t || k || 'PAYERROR')
      # end

      def err_msg
        success
      end

      def uniformed

        # return ErrMsg.get(:resp_sign_error) unless sign_ok == 'true'  # field :sign_ok

        data = _uniformed&.compact

        if data.present? && data[:code] == 600
          return data
        end
        #review: 支付？查询？异步通知？。。。都要更改状态？
        # pay_order.update trade_state: data[:trade_state]
        { code: 0, msg: err_msg, data: data }.compact

      end

    end
  end
end

