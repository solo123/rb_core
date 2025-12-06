# frozen_string_literal: true

module Ns
  class PayOrder
    class Ecp < self
      # 民生分销易转账支付通道

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        ecp.transfer
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      def _forward_for(m, opts)
        if m == :pay_query
          { data: self.slice(Response::PAY_ORDER_LIST + [:trade_state]).rename_keys(_id: :trade_id).compact_blank }
        else
          # 请求的地址要从平台商户的cmbc_config中取
          pm = merchant.platform_merchant
          url = pm.cmbc_config[:ecp_url]
          conn_opts = {
            :ssl => {
              :private_key_file => (Ns::ECP_PRI_KEY % pm.id),
              :cert_chain_file  => (Ns::ECP_PUB_CRT % pm.id),
              :verify_peer      => false
            },
          }
          AsyncHttp.form_post(url, body: transform_signed_for(m, opts), conn_opts: conn_opts).notify(self)
          comm_callback(m, opts)
        end
      end

      def doc_for_pay(opts)
        pm = merchant.platform_merchant
        {
          transCode: 'SCS_T000006',
          clientType: '0',
          clientId: id,
          clientName: mch_trade_id,
          idType: '0',
          idCode: '888888',
          actorName: '转账订单支付',
          actorIdCode: '888888',
          mobile: '888',
          signNo: pm[:cmbc_config][:sign_no]
        }
      end

      def doc_for_pay_query(opts)
        {}
      end

      def doc_for_pay_close(opts)
        pm = merchant.platform_merchant
        {
          transCode: 'SCS_T000007',
          fundAcc: fund_acc,
          signNo: pm[:cmbc_config][:sign_no]
        }
      end

      def doc_for_writeoff(opts)
        pm = merchant.platform_merchant
        {
          transCode: 'SCS_T000007',
          fundAcc: fund_acc,
          signNo: pm[:cmbc_config][:sign_no]
        }
      end

    end
  end
end


