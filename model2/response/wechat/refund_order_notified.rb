# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    class Wechat
      class RefundOrderNotified
        field :req_info, type: String

        before_create do |s|
          next unless comm_ok? #&& req_info?
          s.merge! Hash.from_simple_xml(_req_info_decrypted).rename_keys(RENAME_DICT).merge(sign_ok: true)
        rescue
          s.merge!(sign_ok: false)  #note: 加密方式，没有sign， 补足一个
        end

        # {
        #   out_refund_no: "5b28ff0f01c91129100158fa",
        #   out_trade_no: "5b28fece01c91129100158f8",
        #   refund_account: "REFUND_SOURCE_RECHARGE_FUNDS",
        #   refund_fee: "8",
        #   refund_id: "50000707072018061905125997357",
        #   refund_recv_accout: "支付用户零钱",
        #   refund_request_source: "API",
        #   refund_status: "SUCCESS",
        #   settlement_refund_fee: "8",
        #   settlement_total_fee: "8",
        #   success_time: "2018-06-19 21:03:15",
        #   total_fee: "8",
        #   transaction_id: "4200000113201806199155671391"
        # }
        def _req_info_decrypted
          # warn: 异常机制是啥？
          aes = OpenSSL::Cipher.new('AES-256-ECB')
          aes.decrypt
          aes.key = digest_md5(pay_route.sp_key)
          aes.update(Base64.decode64(req_info.to_s.strip)) + aes.final
        end

        def _uniformed
          s = self
          status = RefundOrder::STATUS[s[:refund_status]]
          ro = RefundOrder.find(s[:refund_order_id])
          ro.update refund_status: status

          # data = {
          #   refund_id:     s[:refund_order_id],
          #   # mch_refund_id: dict[d[:out_refund_no].to_oid],
          #   refund_fee:    s[:refund_fee],
          #   refund_status:  status
          # }

          comm_resp_info + trade_state_info('REFUND') + {refunds: ro.refund_data}
        end
      end
    end
  end
end
