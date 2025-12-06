# frozen_string_literal: true

module Ns
  class PayRoute
    class Zf < self

      # 中付通道

      def basic_info
        {
          _id: _id,
          sp_mch_id: sp_mch_id, # 服务商编号
          channel_mch_id: channel_mch_id, # 商户号
          channel_key: channel_key # 支付渠道秘钥
        }
      end

      def sign! doc
        doc.merge!(signData: doc.md5_signature(channel_key).upcase)
      end

      def sign_ok? doc
        # doc.md5_sign_ok?(channel_key, sign_name: 'signData')
        doc[:signData]&.downcase == doc.except(:signData).md5_signature(channel_key)
      end

    end
  end
end
