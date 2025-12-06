#frozen_string_literal: true

module Ns
  class PayOrder
    class BankCard < self

      # pos机刷卡通道

      def notify_ack
        'SUCCESS'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        bank_card.init
        bank_card.credit
        bank_card.deposit
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

    end
  end
end


