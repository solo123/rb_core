# frozen_string_literal: true

module Ns
  class PayOrder
    class Gzjszx < self
      # 广州结算中心
      field :bank_card_id, type: Integer

      def notify_ack
        'success'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        inward.collection
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      URL = {
        pay:          '/withhold/withhold.json',
        refund:       '/withhold/reversal.json',
      }

      def url_for(m)
        PayRoute::Gzjszx::URL + URL[m]
      end

      # 请求上游
      def _forward_for(m, opts)
        if m == :pay_query || m == :refund_query
          data = self.slice(*Response::PAY_ORDER_LIST).rename_keys(_id: 'trade_id') + { trade_state: trade_state, trade_info: trade_info }
          { code: 0, msg: 'success', data: data }.compact
        else
          AsyncHttp.json_post(url_for(m), body: transform_signed_for(m, opts)).notify(self)
          comm_callback(m, opts)
        end
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        bc = Ns::BankCard.where(merchant_id: merchant_id).find(self[:bank_card_id])
        self_trade_id = rand(10000000..99999999).to_s + rand(10000000..99999999).to_s
        delegate_date = Time.current.to_i.to_s + '000'
        self.update(self_trade_id: self_trade_id, delegate_date: delegate_date)
        doc = {
          amount: total_fee.to_s,
          businessType: pr_info[:business_type],
          currencyCode: 'CNY',
          delegateDate: delegate_date,
          initiatorAreaCode: pr_info[:initiator_area_code],
          initiatorBankAccount: pr_info[:initiator_bank_account],
          initiatorBankCode: pr_info[:initiator_bank_code],
          initiatorCode: pr_info[:initiator_code],
          payBankCode: bc[:pay_bank_code],
          payFlag: '0',
          payerAccount: bc[:account_num],
          payerName: bc[:owner_name],
          receiverCode: bc[:pay_bank_code],
          transactionNum: self_trade_id,
          userNum: merchant_id,
          varMsgLength: '0',
        }
        doc
      end

      def doc_for_pay_query(opts)
        {}
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        bc = Ns::BankCard.where(merchant_id: merchant_id).find(self[:bank_card_id])
        self_refund_id = rand(10000000..99999999).to_s + rand(10000000..99999999).to_s
        ro.update(self_refund_id: self_refund_id)
        ro.update(refund_fee: total_fee) if ro[:refund_fee] != total_fee # 必须全额退
        doc = {
          delegateDate: Time.current.to_i.to_s + '000',
          initiatorCode: pr_info[:initiator_code],
          originalDelegateDate: self[:delegate_date],
          originalTransactionNum: self[:self_trade_id],
          receiverCode: bc[:pay_bank_code],
          transactionNum: self_refund_id,
          varMsgLength: '0',
        }
        doc
      end

      def doc_for_refund_query(opts)
        {}
      end

    end
  end
end


