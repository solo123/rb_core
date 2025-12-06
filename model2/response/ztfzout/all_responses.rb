# frozen_string_literal: true

module Ns
  class Response
    class Ztfzout

      class QuickpayToken
        def _uniformed
          if respcode != 'C000000000'
            return { code: 600, msg: err_msg }
          end

          data = {
            mobile_order_id: merOrderId,
            custid: custId,
            mobile_token: phonetoken,
          }
          pay_order.update(data)

          comm_resp_info + _trade_state_info('USERPAYING')
          # status = 'USERPAYING'
          # data.merge!(_trade_state_info(status))
          # comm_resp_info + data
        end
      end

      class Pay
        def _uniformed
          # 一定是成功或者支付中才过
          if !respcode.in?(['C000000000', 'W000000000'])
            return { code: 600, msg: err_msg }
          end

          data = {}
          if self.try(:payinfo)
            if pay_order.scan_pay?
              data[:code_url] = payinfo
            elsif pay_order.pay_type_alipay? && pay_order.jsapi_pay?
              data[:pay_info] = { trade_no: payinfo[2..-1] }
            else
              data[:pay_info] = payinfo
            end
          end

          if pay_order.micro_pay?
            po_update
            status = 'SUCCESS' if respcode == 'C000000000'
          end
          status = 'SUCCESS' if pay_order.quickpay? && respcode == 'C000000000'
          status ||= 'USERPAYING'
          data.merge!(_trade_state_info(status))
          comm_resp_info + data
        end
      end

      class PayQuery
        def _uniformed
          if respcode != 'C000000000' # 查询时返回的 respcode 一定是 C000000000 才能接着看 orirespcode
            return { code: 600, msg: err_msg }
          end

          po_update
          status = case orirespcode
          when 'C000000000'
            'SUCCESS'
          when 'W000000000'
            'USERPAYING'
          else
            'FAIL'
          end

          data = _trade_state_info(status)
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          # 通知应该一定是成功才有
          if respcode != 'C000000000'
            return { code: 600, msg: err_msg }
          end

          po_update
          comm_resp_info + _trade_state_info('SUCCESS')
        end
      end

      class Refund
        def _uniformed
          # 网关的时候要注意下
          if pay_order.gateway_pay?
            if !respcode.in?(['C000000000', 'W000000000'])
              return { code: 600, msg: err_msg }
            end
          else
            # 一定是成功才过
            if respcode != 'C000000000'
              return { code: 600, msg: err_msg }
            end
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
          # 一定是成功才过
          if respcode != 'C000000000'
            return { code: 600, msg: err_msg }
          end

          status = case oritranstatus
          when '01'
            'SUCCESS'
          when '02'
            'PROCESSING'
          else
            'FAIL'
          end
          refund_status = RefundOrder::STATUS[status]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update! refund_status: refund_status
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
