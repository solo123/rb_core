# frozen_string_literal: true

module Ns
  class Response
    class Snb

      class Pay
        def _uniformed
          _trade_state_info('SUCCESS')
          comm_resp_info
        end
      end

      class PayQuery
        def _uniformed
          status = case orgTransStatus
          when '00'
            'SUCCESS'
          when '02'
            'USERPAYING'
          when '01'
            'FAIL'
          else
            'FAIL'
          end

          data = _trade_state_info(status)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          status = RefundOrder::STATUS['SUCCESS']
          refund_order.update! refund_status: status if refund_order.reload.refund_status == -1

          _trade_state_info('REFUND')
          refund_fee = refund_order.refund_fee
          pay_order.inc refund_fee: refund_fee
          CurrentSummary.sum(pay_order, refund_fee)
          nil
        end
      end

      class RefundQuery
        def _uniformed
          refund_status = orgTransStatus == '00' ? 'SUCCESS' : (orgTransStatus == '02' ? 'PROCESSING' : 'FAIL')
          status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update! refund_status: status
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end
      end

    end
  end
end
