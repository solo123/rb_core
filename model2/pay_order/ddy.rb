# frozen_string_literal: true

module Ns
  class PayOrder
    class Ddy < self
      # 大都云
      field :bank_card_id, type: String

      def notify_ack
        'SUCCESS'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        inward.collection
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      URL = {
        pay:          '/api/trans/single_collect',
        pay_query:    '/api/trans/single_query',
      }

      def url_for(m)
        PayRoute::Ddy::Url + URL[m]
      end

      # 请求上游
      def _forward_for(m, opts)
        AsyncHttp.json_post(url_for(m), body: transform_signed_for(m, opts)).notify(self)
        comm_callback(m, opts)
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        bc = Ns::BankCard.where(merchant_id: merchant_id).find(self[:bank_card_id])
        doc = {
          version: '1.0',
          merchant_id: pr_info[:channel_mch_id],
          agent_merchant_id: PayRoute::Ddy::AgentMerchantId,
          merchant_trans_id: SecureRandom.hex(12),
        }
        content = {
          body: {
            post_script: 'post_script',
            summary: 'summary',
            trade_no: id.to_s,
            currency_code: 'CNY',
            amount: total_fee.to_yuan.to_s,
            protocol_id: bc[:ddy_protocol_id].to_s,
            # notify_url: Url_V2_Notifies.url_for(self),
            bank_code: 'CMBC',
          }
        }
        doc[:business_content] = content
        doc
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        doc = {
          version: '1.0',
          merchant_id: pr_info[:channel_mch_id],
          agent_merchant_id: PayRoute::Ddy::AgentMerchantId,
          merchant_trans_id: SecureRandom.hex(12),
        }
        content = {
          body: {
            org_trade_no: id.to_s,
          }
        }
        doc[:business_content] = content
        doc
      end

    end
  end
end


