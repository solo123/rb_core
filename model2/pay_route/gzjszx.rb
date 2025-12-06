
module Ns
  class PayRoute
    class Gzjszx < self

      def basic_info
        {
          business_type: self[:business_type],
          initiator_area_code: self[:initiator_area_code],
          initiator_code: self[:initiator_code],
          initiator_bank_code: self[:initiator_bank_code],
          initiator_bank_account: self[:initiator_bank_account],
        }
      end

      URL = 'https://withhold-gzjszx-api-test.jingxiantech.com'

      def sign! doc
        doc
      end

      def gzjszx_apply bc
        trade_no = rand(10000000..99999999).to_s + rand(10000000..99999999).to_s
        doc = {
          businessType: basic_info[:business_type],
          contactPhone: bc.contact_mobile,
          delegateDate: Time.current.to_i.to_s + '000',
          initiatorAreaCode: basic_info[:initiator_area_code],
          initiatorCode: basic_info[:initiator_code],
          payBankCode: bc[:pay_bank_code],
          payerAccount: bc[:account_num],
          payerName: bc[:owner_name],
          transactionNum: trade_no,
          userName: bc.merchant.dig(:business, :short_name),
          userNum: bc.merchant_id,
        }
        url = URL + '/contract/create.json'
        resp = HTTParty.post(url, body: doc.to_json, headers: { 'Content-Type' => 'application/json' })
        content = Json(resp.body)
        if content[:code] == 0
          bc.update!(gzjszx_apply_no: trade_no)
        end
        content.merge({ trade_no: trade_no })
      end

    end
  end
end
