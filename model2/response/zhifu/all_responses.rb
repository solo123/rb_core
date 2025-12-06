# frozen_string_literal: true

module Ns
  class Response
    class Zhifu

      class Pay
        def _uniformed
          data = {}
          data[:code_url] = qrCode if pay_order.scan_pay?
          if pay_order.jsapi_pay? || pay_order.jsurl_pay? || pay_order.jsminipg_pay?
            if pay_order.pay_type_alipay?
              data[:pay_info] = { trade_no: prepay_id }
            else
              data[:pay_info] = prepay_id
            end
          end

          po_update
          state ||= 'USERPAYING'
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayQuery
        def _uniformed
          po_update

          data = _trade_state_info(TRADE_STATUSES[trade[:trade_status]])
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          po_update

          state = trade_status == 'SUCCESS' ? 'SUCCESS' : 'USERPAYING'
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          refund_status = RefundOrder::STATUS['PROCESSING']
          refund_order.update! refund_status: refund_status if refund_order.reload.refund_status == -1

          _trade_state_info('REFUND')
          refund_fee = refund_order.refund_fee
          pay_order.inc refund_fee: refund_fee
          CurrentSummary.sum(pay_order, refund_fee)
          nil
        end
      end

      class RefundQuery
        def _uniformed
          refund_status = trade[:trade_status] == 'REFUNDED' ? 'SUCCESS' : 'PROCESSING'
          refund_status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update!(refund_status: refund_status)
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end
      end

    end
  end
end
