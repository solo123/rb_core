# frozen_string_literal: true

module Ns
  class PayRoute
    class Tl < self

      # 通联通道

      def basic_info
        {
          _id: _id,
          sp_mch_id: sp_mch_id, # 机构号
          channel_appid: channel_appid, # 应用id
          channel_mch_id: channel_mch_id, # 商户号
          channel_key: channel_key, # 支付渠道秘钥
          refund_another: self[:refund_another], # 退款方式
          refund_appid: self[:refund_appid], # 退款专用appid，需要特别开，单商户使用，不能配合机构号
        }
      end

      def sign! doc
        if doc[:signtype] == 'RSA'
          s = self[:refund_key].chars.each_slice(64).map {|e| e.join }.join "\n"
          pkey = OpenSSL::PKey::RSA.new(format(Merchant::KEY_TEMPL[:private], s))
          doc.merge(sign: Base64.strict_encode64(pkey.sign('sha1', doc.to_signing_str)))
        else
          doc.merge(sign: digest_md5(doc.merge(key: channel_key).to_signing_str).upcase)
        end
      end

      def verify doc
        doc[:sign]&.downcase == digest_md5(doc.merge(key: channel_key).to_signing_str)
      end

    end
  end
end
