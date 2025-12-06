# frozen_string_literal: true

module Ns
  class Response
    class Gzjszx

      class Pay
        def _uniformed
          data = {}
          po_update
          state = 'USERPAYING'
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          po_update

          state = errorType == 'I1' ? 'SUCCESS' : 'FAIL'
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          status = RefundOrder::STATUS['PROCESSING']
          refund_order.update! refund_status: status if refund_order.reload.refund_status == -1

          _trade_state_info('REFUND')
          refund_fee = refund_order.refund_fee
          pay_order.inc refund_fee: refund_fee
          CurrentSummary.sum(pay_order, refund_fee)
          nil
        end
      end

      class RefundOrderNotified
        def _uniformed
          refund_status = errorType == 'I1' ? 'SUCCESS' : 'FAIL'
          refund_status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find_by(self_refund_id: self[:transactionNum])
          ro.update!(refund_status: refund_status)
          # 如果是失败，要扣除pay_order中退款金额和今日退款
          if refund_status == 'FAIL'
            refund_fee = -1 * refund_order.refund_fee
            pay_order.inc refund_fee: refund_fee
            CurrentSummary.sum(pay_order, refund_fee)
          end
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end
      end

    end
  end
end
