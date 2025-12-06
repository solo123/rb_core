# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Settlement

    class Bjrcb < self
      AMOUNT_LEVEL = 5000
      TIME_RANGE   = '08:00'..'22:00'

      # S_MCH_ID = 'C149700691392210854'
      # S_KEY    = 'e098e2a9356e4431bf8c65a169cb61f3'
      #S_URL    = 'http://brcb.pufubao.net/T0Settle'
      S_URL    = 'http://bjrcb-pay.xianyizu.com/T0Settle'

      # as_json_filter without:, with:

      def try_commit_d0
        return unless r = Settlement.where(id: id, status: 'new').gte(amount: AMOUNT_LEVEL).find_one_and_update(
          {:$set => {status: 'pending'}},
          return_document: :after
        )
        doc = {
            order_num: r.ch_trade_ids.join(','),
            order_count: r.ch_trade_ids.size,
            mch_id: r.pay_route[:channel_mch_id],
            out_trade_no: r.id.to_s
        }
        doc[:sign] = digest_md5(doc.to_signing_str + r.pay_route[:channel_key])
        # r = HTTParty.post url, body: Json(doc)
        AsyncHttp.post(S_URL, body: Json(doc)).notify(self)

        on_succeed do |http|
          t = Json(http.response)
          # fixme: need verify sign.
          s = t[:return_code] == 'SUCCESS' ? 'success' : 'fail'
          set_t0_status status: s, debug_doc: t
        end

        on_fail do |doc|
          s = 'fail'
          set_t0_status status: s, debug_doc: doc
        end
      end
    end

  end
end

