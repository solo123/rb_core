# frozen_string_literal: true

module Ns
  class PayOrder
    class Cashier < self
      # 收银台中转
      field :redirect_type, type: String
      field :redirect_path, type: String

      # 支持的pay_type
      PAY_TYPE = %w[
        cashier.init
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      def cashier_url
        {
          trade_id: id,
          cashier_url: "#{ MyEnv.config[:mch_domain_url] }/cashier?merchant_id=#{ merchant_id }&trade_id=#{ id }&total_fee=#{ total_fee.to_s }&cashier_type=#{ self[:cashier_type].to_s }",
        }
      end

      # 收银台无法请求上游，直接返回
      def _forward_for(m, opts)
        if m == :pay_query
          {
            code: 0,
            msg: 'success',
            data: (self.slice(Response::PAY_ORDER_LIST) + { trade_state: trade_state }).rename_keys(_id: 'trade_id'),
          }
        else
          {
            code: 600,
            msg: 'cashier_not_support',
          }
        end
      end

    end
  end
end


