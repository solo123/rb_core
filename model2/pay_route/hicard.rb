# frozen_string_literal: true

module Ns
  class PayRoute
    class Hicard < self

      # 汇卡通道

      # ORGAN_NO = '44010248'
      # HICARD_KEY = '5abdc14a92fb73a921416f0e67212eaf'

      def basic_info
        {
          _id: _id,
          sp_mch_id: sp_mch_id, # 机构号
          channel_mch_id: channel_mch_id, # 商户号
          channel_key: channel_key, # 支付渠道秘钥
          is_out_fee: self.try(:is_out_fee)
        }
      end

      def sign! doc
        doc.merge(sign: digest_md5(doc.to_signing_str + '&' + channel_key))
      end

      def verify doc
        doc[:sign] == digest_md5(doc.to_signing_str + '&' + channel_key)
      end

    end
  end
end
