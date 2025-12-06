# frozen_string_literal: true

module Ns
  class PayRoute
    class Wqf < self

      # 微企付

      def basic_info
        {
          channel_mch_id: channel_mch_id,
          ent_acct_id: ent_acct_id,
          ent_name: ent_name,
          bank_account_number_last4: bank_account_number_last4,
        }
      end

      def sign! doc, url, method
        extract = doc.extract!(:tbel_encrypt)
        {
          'content-type' => 'application/json',
          'Authorization' => WqfUtils.sign(method, url, (method == 'GET' ? '' : doc.to_json)),
          'TBEP-Encrypt' => extract[:tbel_encrypt],
        }.compact_blank
      end

    end
  end
end
