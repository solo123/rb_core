# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    class Wechat
      class PayClose
        def _uniformed
          trade_state_info('CLOSED')
          nil
        end
      end

      class PayReverse
        def _uniformed
          k = pay_order.trade_state == TRADE_STATE['SUCCESS'] ? 'REFUND' : 'TRADE_CLOSED'
          _trade_state_info(k)
          if k == 'REFUND'
            pay_order.inc refund_fee: pay_order[:total_fee]
            CurrentSummary.sum(pay_order, pay_order[:total_fee])
          end
          nil
        end
      end

      class Refund
        def _uniformed
          status = RefundOrder::STATUS['PROCESSING']
          refund_order.update! refund_status: status if refund_order.reload.refund_status == -1

          trade_state_info('REFUND')
          pay_order.inc refund_fee: refund_fee
          CurrentSummary.sum(pay_order, refund_fee)
          nil
        end
      end

      class PayOrderNotified
        def _uniformed
          po_data = self.slice(:appid, :sub_appid, :openid, :sub_openid, :bank_type, :fee_type, :is_subscribe, :sub_is_subscribe)
          pay_order.update po_data

          pay_order.update out_trade_id: out_trade_id if out_trade_id?
          comm_resp_info + trade_state_info(result_code)
        end
      end

      # [
      #   "USERPAYING",
      #   "SUCCESS",
      #   "NOTPAY",
      #   "CLOSED",
      #   "REFUND",
      #   "PAYERROR",
      #   "REVOKED"
      # ]
      class PayQuery
        def _uniformed
          po_data = self.slice(:appid, :sub_appid, :openid, :sub_openid, :bank_type, :fee_type, :is_subscribe, :sub_is_subscribe)
          pay_order.update po_data

          pay_order.update out_trade_id: out_trade_id if out_trade_id?

          if trade_state == 'REVOKED'
            k = TRADE_STATE.key(pay_order.trade_state)
          end
          comm_resp_info + _trade_state_info(k || trade_state)
        end
      end

    end
  end
end

