# frozen_string_literal: true

module Ns
  class Response
    class Ecp

      class Pay
        def _uniformed
          pm = pay_order.merchant.platform_merchant
          data = { pay_info:
            {
              fund_acc_name: fundAccName,
              fund_acc: fundAcc,
              ecp_bank_branch: pm.cmbc_config[:ecp_bank_branch]
            }
          }
          pay_order.update(fund_acc: fundAcc)

          data.merge!(_trade_state_info('WAIT_BUYER_PAY'))
          comm_resp_info + data
        end
      end

      class PayClose
        def _uniformed
          _trade_state_info('CLOSED')
          nil
        end
      end

      class Writeoff
        def _uniformed
          # po = pay_order
          # if po.actual_fee == po.total_fee
          #   writeoff_state = 1
          # else
          #   writeoff_state = 2
          # end
          # po.update(writeoff_state: writeoff_state)
          pay_order.mg_update(writeoff_state: true)

          nil
        end
      end

    end
  end
end
