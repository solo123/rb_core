# frozen_string_literal: true

module Ns
  class Response
    class Hicard

      class Pay
        def _uniformed
          # 支付只有wechat.jsapi和alipay.scan，所以只能返回00
          return { code: 600, msg: err_msg } if respCode == '99'

          data = {}
          data[:code_url] = qrURL if pay_order.scan_pay?
          data[:pay_info] = payInfo if pay_order.jsapi_pay? || pay_order.jsminipg_pay?

          # po_update
          # if pay_order.micro_pay?
          #   state = trxstatus == '0000' ? 'SUCCESS' : 'USERPAYING'
          # end
          state ||= 'USERPAYING'
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayQuery
        def _uniformed
          # po_update

          if pay_order.trade_state == 1
            # 如果已经退款，不能走这里更新pay_order状态
            data = _trade_state_info('REFUND')
            comm_resp_info + data
          else
            state = respCode == '00' ? 'SUCCESS' : 'USERPAYING'
            data = _trade_state_info(state)
            comm_resp_info + data
          end
        end
      end

      class PayOrderNotified
        def _uniformed
          # 通知必定是00
          return { code: 600, msg: err_msg } if respCode != '00'

          # po_update

          state = 'SUCCESS'
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          # 退款必定返回00
          return { code: 600, msg: err_msg } if respCode != '00'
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
          refund_status = respCode == '00' ? 'SUCCESS' : 'PROCESSING'
          refund_status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update!(refund_status: refund_status)
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end
      end

    end
  end
end
