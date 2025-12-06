# frozen_string_literal: true

module Ns
  class Response
    class Cmbc

      class Pay
        def _uniformed
          data = {}
          if remark.present?
            # 微信的要去掉前面的字符
            data[:code_url] = remark.sub('picURL=', '')
            # 支付宝还要去掉最后面的 |
            if pay_order.pay_type_alipay?
              data[:code_url] = data[:code_url][0..-2]
            end
          elsif payInfo['prepayId']
            # info = payInfo.split('|')
            # pay_info        = {
            #   appId:     info[4][6..-1],
            #   timeStamp: info[1][10..-1],
            #   nonceStr:  info[2][9..-1],
            #   package:   "prepay_id=#{ info[0][9..-1] }",
            #   signType:  'RSA',
            #   paySign:   info[3][8..-1]
            # }
            # 小微改动后，不是固定返回，依据json格式来
            info = payInfo.split('|').compact.map{ |i| i.sub('=', ':').split(':') }.to_h
            pay_info = {
              appId: info['appId'],
              timeStamp: info['timeStamp'],
              nonceStr: info['nonceStr'],
              package: "prepay_id=#{ info['prepayId'] }",
              signType: info['signType'],
              paySign: info['paySign'],
            }
            data.merge!(pay_info: pay_info.to_json)
          end
          if pay_order.micro_pay?
            s = _trade_state_info(STATUSES[tradeStatus])
          else
            s = _trade_state_info(STATUSES['R'])
          end
          data.merge!(s)
          comm_resp_info + data
        end
      end

      class PayQuery
        def _uniformed
          po_update

          data = _trade_state_info(STATUSES[tradeStatus])
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        # index_unique_sparse :pay_order_id  #review: 用于去重，防止同一单，多次通知。
        validates_uniqueness_of :pay_order_id

        def _uniformed
          po_update

          data = _trade_state_info(STATUSES[tradeStatus])
          comm_resp_info + data
        end
      end

      class Refund

        def _uniformed
          if bankTradeNo.present?
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update(ch_refund_id: bankTradeNo)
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
          status = RefundOrder::STATUS[STATUSES[tradeStatus]]
          ro = RefundOrder.find(self[:refund_order_id])
          ro.update! refund_status: status
          # data = {
          #   refund_id:     ro._id,
          #   mch_refund_id: ro.mch_refund_id,
          #   refund_fee:    ro.refund_fee,
          #   refund_status: status
          # }
          comm_resp_info + _trade_state_info('REFUND') + {refunds: ro.refund_data}
        end

      end

    end
  end
end
