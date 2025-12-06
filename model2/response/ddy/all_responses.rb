# frozen_string_literal: true

module Ns
  class Response
    class Ddy

      class Pay
        def _uniformed
          data = {}
          po_update
          state = business_status == '1' ? 'SUCCESS' : (business_status == '-1' ? 'USERPAYING' : 'FAIL')
          data.merge!(_trade_state_info(state))
          comm_resp_info + data
        end
      end

      class PayQuery
        def _uniformed
          po_update
          state = business_status == '1' ? 'SUCCESS' : (business_status == '-1' ? 'USERPAYING' : 'FAIL')
          data = _trade_state_info(state)
          comm_resp_info + data
        end
      end

    end
  end
end
