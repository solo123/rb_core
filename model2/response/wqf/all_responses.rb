# frozen_string_literal: true

module Ns
  class Response
    class Wqf

      class Pay
        def _uniformed
          po_update
          data = _trade_state_info('USERPAYING')
          comm_resp_info + data
        end
      end

      class PayLink
        def _uniformed
          data = {}
          if pay_order.pay_type == 'wqf.h5'
            data[:pay_url] = self[:wx_h5][:wx_h5]
          elsif pay_order.pay_type == 'wqf.app'
            data[:pay_url] = self[:app_h5][:app_h5]
          end
          # data.merge!(_trade_state_info('USERPAYING'))
          data.merge!({ trade_state: pay_order.trade_state, trade_info: pay_order.trade_info })
          comm_resp_info + data
        end
      end

      class PayClose
        def _uniformed
          _trade_state_info('TRADE_CLOSED')
          nil
        end
      end

      class PayQuery
        def _uniformed
          po_update

          data = _trade_state_info(STATUSES[pay_status])
          comm_resp_info + data
        end
      end

      class PayOrderNotified
        def _uniformed
          po_update

          data = _trade_state_info(STATUSES[status])
          comm_resp_info + data
        end
      end

    end
  end
end
