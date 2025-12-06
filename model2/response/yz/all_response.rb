# frozen_string_literal: true

module Ns
  class Response
    class Yz

      class Pay
        def _uniformed
          data = {}
          data[:code_url] = qrCode if self.try(:qrCode)
          data[:pay_info] = payInfo if self.try(:payInfo)

          if pay_order.micro_pay?
            pay_order.update ch_trade_id: self[:tradeId] if self[:tradeId]

            state = status == 0 ? 'USERPAYING' : (status == 1 ? 'SUCCESS' : 'FAIL')
          end
          state ||= 'USERPAYING'
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayReverse
        def _uniformed
          if status == 2
            _trade_state_info('TRADE_CLOSED')
            nil
          else
            { code: 600, msg: (status == 1 ? '撤销失败' : '状态未知') }
          end
        end
      end

      class PayQuery
        def _uniformed
          if pay_order.bank_card?
            # 刷卡回调处理
            pay_type = HTTParty.get('https://md.pooul.com/card_bins/query?bin=' + payAccount[0, 6]).parsed_response
            m = pay_order.merchant
            q = { merchant_id: m.id, pay_type: pay_type }
            pr = PayRoute.enabled.where(q).sample
            if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
              q[:merchant_id] = m[:platform_merchant_id]
              pr = PayRoute.enabled.where(q).sample
            end
            return { code: 600, msg: :no_route_err } if pr.nil?
            return { code: 600, msg: :no_rate } if pr[:settle_rate].blank?
            settle_rate = pr[:settle_rate]
            trade_fee = calc_trade_fee(pay_order.total_fee, settle_rate)
            if pay_type == 'bank_card.deposit' # 如果储蓄卡刷卡，有封顶手续费
              trade_fee = pr[:top_fee].to_i if trade_fee > pr[:top_fee].to_i
            end
            settle_fee = pay_order.total_fee - trade_fee
            pay_order.update({
              pay_type: pay_type,
              pay_route_id: pr.id,
              ch_trade_id: self.try(:tradeId),
              settle_rate: settle_rate,
              trade_fee: trade_fee,
              settle_fee: settle_fee,
              user_info: payAccount
            }.compact)
          else
            pay_order.update({
              ch_trade_id: self.try(:tradeId)
            }.compact)
          end

          if pay_order.trade_state == 1
            # 如果已经退款，不能走这里更新pay_order状态
            data = _trade_state_info('REFUND')
            comm_resp_info + data
          else
            # state = tradeStatus == 5 ? 'USERPAYING' : (tradeStatus == 2 ? 'SUCCESS' : 'FAIL')
            if self[:status].present? # 有status的是v2接口
              state = tradeStatus == 1 ? 'SUCCESS' : (tradeStatus == 2 ? 'FAIL' : 'USERPAYING')
            else
              state = tradeStatus == 2 ? 'SUCCESS' : (tradeStatus == 3 ? 'FAIL' : 'USERPAYING')
            end
            data = _trade_state_info(state)
            comm_resp_info + data
          end
        end
      end

      class PayOrderNotified
        def _uniformed
          if pay_order.bank_card?
            # 刷卡回调处理
            pay_type = HTTParty.get('https://md.pooul.com/card_bins/query?bin=' + payAccount[0, 6]).parsed_response
            m = pay_order.merchant
            q = { merchant_id: m.id, pay_type: pay_type }
            pr = PayRoute.enabled.where(q).sample
            if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
              q[:merchant_id] = m[:platform_merchant_id]
              pr = PayRoute.enabled.where(q).sample
            end
            return { code: 600, msg: :no_route_err } if pr.nil?
            return { code: 600, msg: :no_rate } if pr[:settle_rate].blank?
            settle_rate = pr[:settle_rate]
            trade_fee = calc_trade_fee(pay_order.total_fee, settle_rate)
            if pay_type == 'bank_card.deposit' # 如果储蓄卡刷卡，有封顶手续费
              trade_fee = pr[:top_fee].to_i if trade_fee > pr[:top_fee].to_i
            end
            settle_fee = pay_order.total_fee - trade_fee
            pay_order.update({
              pay_type: pay_type,
              pay_route_id: pr.id,
              ch_trade_id: self.try(:tradeId),
              settle_rate: settle_rate,
              trade_fee: trade_fee,
              settle_fee: settle_fee,
              user_info: payAccount
            }.compact)
          else
            pay_order.update({
              ch_trade_id: self.try(:tradeId)
            }.compact)
          end

          # state = tradeStatus == 5 ? 'USERPAYING' : (tradeStatus == 2 ? 'SUCCESS' : 'FAIL')
          state = tradeStatus == 2 ? 'SUCCESS' : (tradeStatus == 3 ? 'FAIL' : 'USERPAYING')
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

      class Refund

        def _uniformed
          refund_order.update(ch_refund_id: refundId) if refundId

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
          # refund_status = tradeStatus == 5 ? 'PROCESSING' : (tradeStatus == 2 ? 'SUCCESS' : 'FAIL')
          refund_status = tradeStatus == 2 ? 'SUCCESS' : (tradeStatus == 3 ? 'FAIL' : 'PROCESSING')
          refund_status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update!(refund_status: refund_status, ch_refund_id: self[:tradeId])
          # 如果是刷卡的，还需要更新pay_order
          if ro.pay_type['bank_card'] && pay_order.reload.trade_state == 0
            _trade_state_info('REFUND')
            refund_fee = ro.refund_fee
            pay_order.inc refund_fee: refund_fee
            CurrentSummary.sum(pay_order, refund_fee)
          end
          # data = {
          #   refund_id:     ro._id,
          #   mch_refund_id: ro.mch_refund_id,
          #   refund_fee:    ro.refund_fee,
          #   refund_status: refund_status
          # }
          comm_resp_info + _trade_state_info('REFUND') + { refunds: ro.refund_data }
        end

      end

      class RefundOrderNotified
        def _uniformed
          # refund_status = tradeStatus == 5 ? 'PROCESSING' : (tradeStatus == 2 ? 'SUCCESS' : 'FAIL')
          refund_status = tradeStatus == 2 ? 'SUCCESS' : (tradeStatus == 3 ? 'FAIL' : 'PROCESSING')
          refund_status = RefundOrder::STATUS[refund_status]
          ro = RefundOrder.find(self[:outTransId])
          ro.update!(refund_status: refund_status, ch_refund_id: self[:tradeId])
          # 如果是刷卡的，还需要更新pay_order
          if ro.pay_type['bank_card'] && pay_order.reload.trade_state == 0
            _trade_state_info('REFUND')
            refund_fee = ro.refund_fee
            pay_order.inc refund_fee: refund_fee
            CurrentSummary.sum(pay_order, refund_fee)
          end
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
