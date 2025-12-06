#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Bjrcb < PayRoute

      def pay(pay_order)
        super
        on_succeed do |http|
          if http.response_header.status == 302
            doc = {
              result_code:  0,
              trade_id:     pay_order.id,
              mch_trade_id: pay_order[:mch_trade_id],
              pay_type:     pay_order[:pay_type],
              merchant_id:  pay_order[:merchant_id],
              pay_url:      http.response_header.location
            }
            receivers.notify(data: doc)
            next
          end
          resp_doc = validated_resp_doc(http.response, __method__)
          if resp_doc.nil?
            receivers.notify 'resp_validate_err'
            next
          end

          # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
          r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id

          receivers.notify tran_doc.resp_translate(r)
        end
      end

      def signature(doc)
        digest_md5(doc.to_signing_str + share_key)
      end

    end
  end
end
