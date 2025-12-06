# frozen_string_literal: true

module Ns
  class Response
    class Zt

      class QuickpayToken
        def _uniformed
          if respCode != 'C000000000'
            return { code: 600, msg: respMsg }
          end

          data = {
            mobile_token: phoneToken,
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
          if pay_order.quickpay?
            return { code: 600, msg: respMsg } if respCode != 'C000000000'
            status = state == '00' ? 'SUCCESS' : 'USERPAYING'
            pay_order.update(out_trade_id: refNo)
            return comm_resp_info + _trade_state_info(status)
            # 快捷不可以往下走，参数不一致
          end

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
            # pay_order.update bank_type: self[:banktype]
            po_update
            status = 'SUCCESS' if respcode == 'C000000000'
          end
          status ||= 'USERPAYING'
          data.merge!(_trade_state_info(status))
          comm_resp_info + data
        end
      end

      class PayClose
        def _uniformed
          if respcode != 'EQR2000003' # 关单时一定是返回 EQR2000003 才算成功
            return { code: 600, msg: err_msg }
          end

          _trade_state_info('CLOSED')
          nil
        end
      end

      class PayQuery
        def _uniformed
          if pay_order.quickpay?
            return { code: 600, msg: respMsg } if respCode != 'C000000000'
            status = txnState == '1' ? 'SUCCESS' : (txnState == '0' ? 'USERPAYING' : 'FAIL')
            return comm_resp_info + _trade_state_info(status)
            # 快捷不可以往下走，参数不一致
          end

          if respcode != 'C000000000' # 查询时返回的 respcode 一定是 C000000000 才能接着看 orirespcode
            return { code: 600, msg: err_msg }
          end

          # pay_order.update bank_type: self[:banktype]
          po_update
          status = case orirespcode
          when 'C000000000'
            'SUCCESS'
          when 'W000000000'
            'USERPAYING'
          when 'EQR2000003'
            'CLOSED'
          else
            'FAIL'
          end

          data = _trade_state_info(status)
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          if pay_order.quickpay?
            return { code: 600, msg: respMsg } if respCode != 'C000000000'
            status = state == '00' ? 'SUCCESS' : 'USERPAYING'
            return comm_resp_info + _trade_state_info(status)
            # 快捷不可以往下走，参数不一致
          end

          # 通知应该一定是成功才有，不过支付中也暂时给过吧，应该不会通知支付中的过来
          if !respcode.in?(['C000000000', 'W000000000'])
            return { code: 600, msg: err_msg }
          end

          # pay_order.update bank_type: self[:banktype]
          po_update
          status = respcode == 'C000000000' ? 'SUCCESS' : 'USERPAYING'

          # 20211019 add 银联的交易事先不知道卡种，就不知道费率，所以在这里更改费率
          trade_fee = feeamount.to_cent
          settle_fee = pay_order.total_fee - trade_fee
          pay_order.update!(trade_fee: trade_fee, settle_fee: settle_fee)
          pay_order.reload

          data = _trade_state_info(status)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          if pay_order.quickpay?
            return { code: 600, msg: respMsg } if respCode != 'C000000000'
            status = tranRespCode == '00' ? RefundOrder::STATUS['SUCCESS'] : RefundOrder::STATUS['PROCESSING']
            refund_order.update! refund_status: status if refund_order.reload.refund_status == -1
            refund_order.update! out_refund_id: self[:refNo] if self[:refNo].present?
            refund_fee = refund_order.refund_fee
            pay_order.inc refund_fee: refund_fee
            CurrentSummary.sum(pay_order, refund_fee)
            return nil
            # 快捷不可以往下走，参数不一致
          end

          # 一定是成功才过
          if respcode != 'C000000000'
            return { code: 600, msg: err_msg }
          end

          status = RefundOrder::STATUS['PROCESSING']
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
          if pay_order.quickpay?
            return { code: 600, msg: respMsg } if respCode != 'C000000000'
            status = txnState == '1' ? RefundOrder::STATUS['SUCCESS'] : (txnState == '0' ? RefundOrder::STATUS['PROCESSING'] : RefundOrder::STATUS['FAIL'])
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update! refund_status: status
            ro.update! out_refund_id: self[:refNo] if self[:refNo].present?
            return comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
            # 快捷不可以往下走，参数不一致
          end

          # 一定是成功才过
          if respcode != 'C000000000'
            return { code: 600, msg: err_msg }
          end

          refund_status = orirespcode == 'C000000000' ? 'SUCCESS' : (orirespcode == 'W000000000' ? 'PROCESSING' : 'FAIL')
          status = RefundOrder::STATUS[refund_status]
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

      class RefundOrderNotified
        def _uniformed
          # 一定是成功才过
          if respCode != 'C000000000'
            return { code: 600, msg: respMsg }
          end
          status = tranRespCode == '00' ? RefundOrder::STATUS['SUCCESS'] : RefundOrder::STATUS['PROCESSING']
          ro = RefundOrder.find_by(self_refund_id: merOrderId)
          ro.update! refund_status: status
          ro.update! out_refund_id: self[:refNo] if self[:refNo].present?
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
