# frozen_string_literal: true

module Ns
  class Response
    class Tl

      class Pay
        def _uniformed
          if trxstatus == '1001'
            return { code: 600, msg: err_msg }
          end
          data = {}
          data[:code_url] = payinfo if pay_order.scan_pay?
          data[:pay_info] = payinfo if pay_order.jsapi_pay? || pay_order.jsurl_pay? || pay_order.jsminipg_pay?

          po_update
          if pay_order.micro_pay?
            state = trxstatus == '0000' ? 'SUCCESS' : 'USERPAYING'
          end
          state ||= 'USERPAYING'
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayReverse
        def _uniformed
          if trxstatus == '0000'
            # 撤销接口实际就是去退款。。。
            _trade_state_info('REFUND')
            pay_order.inc refund_fee: pay_order[:total_fee]
            CurrentSummary.sum(pay_order, pay_order[:total_fee])
            nil
          else
            { code: 600, msg: errmsg }
          end
        end
      end

      class PayQuery
        def _uniformed
          # if pay_order.bank_card?
          #   # 刷卡回调处理
          #   pay_type = HTTParty.get('https://md.pooul.com/card_bins/query?bin=' + payAccount[0, 6]).parsed_response
          #   m = pay_order.merchant
          #   q = { merchant_id: m.id, pay_type: pay_type }
          #   pr = PayRoute.enabled.where(q).sample
          #   if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
          #     q[:merchant_id] = m[:platform_merchant_id]
          #     pr = PayRoute.enabled.where(q).sample
          #   end
          #   return { code: 600, msg: :no_route_err } if pr.nil?
          #   return { code: 600, msg: :no_rate } if pr[:settle_rate].blank?
          #   settle_rate = pr[:settle_rate]
          #   trade_fee = calc_trade_fee(pay_order.total_fee, settle_rate)
          #   if pay_type == 'bank_card.deposit' # 如果储蓄卡刷卡，有封顶手续费
          #     trade_fee = pr[:top_fee].to_i if trade_fee > pr[:top_fee].to_i
          #   end
          #   settle_fee = pay_order.total_fee - trade_fee
          #   pay_order.update({
          #     pay_type: pay_type,
          #     ch_trade_id: self.try(:tradeId),
          #     settle_rate: settle_rate,
          #     trade_fee: trade_fee,
          #     settle_fee: settle_fee,
          #     user_info: payAccount
          #   }.compact)
          # else
          #   pay_order.update({
          #     ch_trade_id: self.try(:tradeId)
          #   }.compact)
          # end
          po_update

          if pay_order.trade_state == 1
            # 如果已经退款，不能走这里更新pay_order状态
            data = _trade_state_info('REFUND')
            comm_resp_info + data
          else
            state = trxstatus == '0000' ? 'SUCCESS' : ((pay_order.time_expire.present? && (pay_order.time_expire < Time.current)) ? 'CLOSED' : 'USERPAYING')
            # 20210809 add 如果是通知和查询一起来。查询得到的结果是支付中，而通知在前一点时间来，那么会导致预下单通知失败。这里不能从支付成功改回支付中
            state = 'SUCCESS' if pay_order.reload.trade_state == 0 && state == 'USERPAYING'
            data = _trade_state_info(state)
            comm_resp_info + data
          end
        end
      end

      class PayOrderNotified
        def _uniformed
          # if pay_order.bank_card?
          #   # 刷卡回调处理
          #   pay_type = HTTParty.get('https://md.pooul.com/card_bins/query?bin=' + payAccount[0, 6]).parsed_response
          #   m = pay_order.merchant
          #   q = { merchant_id: m.id, pay_type: pay_type }
          #   pr = PayRoute.enabled.where(q).sample
          #   if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
          #     q[:merchant_id] = m[:platform_merchant_id]
          #     pr = PayRoute.enabled.where(q).sample
          #   end
          #   return { code: 600, msg: :no_route_err } if pr.nil?
          #   return { code: 600, msg: :no_rate } if pr[:settle_rate].blank?
          #   settle_rate = pr[:settle_rate]
          #   trade_fee = calc_trade_fee(pay_order.total_fee, settle_rate)
          #   if pay_type == 'bank_card.deposit' # 如果储蓄卡刷卡，有封顶手续费
          #     trade_fee = pr[:top_fee].to_i if trade_fee > pr[:top_fee].to_i
          #   end
          #   settle_fee = pay_order.total_fee - trade_fee
          #   pay_order.update({
          #     pay_type: pay_type,
          #     ch_trade_id: self.try(:tradeId),
          #     settle_rate: settle_rate,
          #     trade_fee: trade_fee,
          #     settle_fee: settle_fee,
          #     user_info: payAccount
          #   }.compact)
          # else
          #   pay_order.update({
          #     ch_trade_id: self.try(:tradeId)
          #   }.compact)
          # end
          po_update

          state = trxstatus == '0000' ? 'SUCCESS' : 'USERPAYING'
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

      class Refund
        def _uniformed
          if trxstatus == '1001'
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
          if trxstatus == '1001'
            return { code: 600, msg: err_msg }
          end
          pr_info = pay_order.pay_route.basic_info
          if pay_order.gateway_pay? || pr_info[:refund_another]
            refund_status = trxstatus == '0000' ? 'SUCCESS' : 'PROCESSING'
            refund_status = RefundOrder::STATUS[refund_status]
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update!(refund_status: refund_status)
          else
            refund_status = trxstatus == '3050' ? 'SUCCESS' : 'PROCESSING'
            refund_status = RefundOrder::STATUS[refund_status]
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update!(refund_status: refund_status)
          end
          # 如果是刷卡的，还需要更新pay_order
          # if ro.pay_type['bank_card'] && pay_order.reload.trade_state == 0
          #   _trade_state_info('REFUND')
          #   refund_fee = ro.refund_fee
          #   pay_order.inc refund_fee: refund_fee
          #   CurrentSummary.sum(pay_order, refund_fee)
          # end
          # data = {
          #   refund_id:     ro._id,
          #   mch_refund_id: ro.mch_refund_id,
          #   refund_fee:    ro.refund_fee,
          #   refund_status: refund_status
          # }
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end
      end

    end
  end
end
