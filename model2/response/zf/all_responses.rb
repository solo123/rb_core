# frozen_string_literal: true

module Ns
  class Response
    class Zf

      class Pay
        def _uniformed
          data = {}
          data[:code_url] = qrCode if self.try(:qrCode)
          data[:pay_info] = payInfo if self.try(:payInfo)

          if pay_order.micro_pay?
            # po_data = self.slice(:appid, :sub_appid, :openid, :sub_openid, :bank_type, :fee_type, :is_subscribe, :sub_is_subscribe)
            # pay_order.update po_data
            # pay_order.update out_trade_id: out_trade_id if out_trade_id?

            status = tradeStatus
          end
          status ||= 'USERPAYING'
          data.merge!(_trade_state_info(status))
          comm_resp_info + data
        end
      end

      class PayQuery
        def _uniformed
          po_update

          data = _trade_state_info(tradeStatus)
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          po_update

          data = _trade_state_info(tradeStatus)
          comm_resp_info + data
        end
      end

      class Refund

        def _uniformed
          if ch_trade_id
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update(ch_refund_id: ch_trade_id)
          end

          status = RefundOrder::STATUS['PROCESSING']
          refund_order.update! refund_status: status if refund_order.reload.refund_status == -1

          _trade_state_info('REFUND')
          # refund_fee = refund_order.refund_fee
          refund_fee = pay_order.total_fee
          pay_order.inc refund_fee: refund_fee
          CurrentSummary.sum(pay_order, refund_fee)
          nil
        end

      end

      class RefundQuery

        def _uniformed
          status = RefundOrder::STATUS[refundStatus]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update! refund_status: status
          # data = {
          #   refund_id:     ro._id,
          #   mch_refund_id: ro.mch_refund_id,
          #   refund_fee:    ro.refund_fee,
          #   refund_status: status
          # }
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end

      end

    end
  end
end
