# frozen_string_literal: true

module Ns
  class Response
    class Jl

      class Pay
        def _uniformed
          if status == '3'
            return { code: 600, msg: err_msg }
          end
          data = {}
          data[:code_url] = code_url if pay_order.scan_pay?
          if pay_order.jsapi_pay? || pay_order.jsurl_pay? || pay_order.jsminipg_pay?
            if pay_order.pay_type_alipay?
              data[:pay_info] = { trade_no: pay_info }
            else
              data[:pay_info] = pay_info
            end
          end

          po_update
          if pay_order.micro_pay?
            state = status == '2' ? 'SUCCESS' : 'USERPAYING'
          end
          state ||= 'USERPAYING'
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayClose
        def _uniformed
          if status == '3'
            return { code: 600, msg: err_msg }
          end
          _trade_state_info('TRADE_CLOSED')
          nil
        end
      end

      class PayReverse
        def _uniformed
          if status == '3'
            return { code: 600, msg: err_msg }
          end
          k = pay_order.trade_state == TRADE_STATE['SUCCESS'] ? 'REFUND' : 'TRADE_CLOSED'
          _trade_state_info(k)
          if k == 'REFUND'
            pay_order.inc refund_fee: pay_order[:total_fee]
            CurrentSummary.sum(pay_order, pay_order[:total_fee])
          end
          nil
        end
      end

      class PayQuery
        def _uniformed
          po_update

          data = _trade_state_info(STATUSES[status])
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          po_update

          state = status == '2' ? 'SUCCESS' : 'USERPAYING'
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          if status == '3'
            return { code: 600, msg: err_msg }
          end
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
          if status == '3'
            return { code: 600, msg: err_msg }
          end
          refund_status = status == '2' ? 'SUCCESS' : 'PROCESSING'
          refund_status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update!(refund_status: refund_status)
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end
      end

    end
  end
end
