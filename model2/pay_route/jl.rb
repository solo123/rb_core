# frozen_string_literal: true

module Ns
  class PayRoute
    class Jl < self

      # 嘉联通道

      def basic_info
        {
          _id: _id,
          sp_mch_id: sp_mch_id, # 机构号
          channel_mch_id: channel_mch_id, # 商户号
          channel_key: channel_key, # 支付渠道秘钥
        }
      end

      JL_PUBLIC = OpenSSL::PKey::RSA.new(<<~rsa_key)
        -----BEGIN PUBLIC KEY-----
        MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEApBcVclyaOpaklXp6xOhC
        gHQtGugF7xQVd09ZcZJzCZEBA/xeAJvck5nL/c7u2s3rafmdJcSDgbPxInae+fy7
        3DCwPw/b53cPkbC7ahkSLQST62aNfFkCWW2XM3rLxYTt7TZ/VuBblGufMpYX7bm/
        jI8Cs5qut9Vdnxhfh1N7/z8P3RNozB3rxXRSqZAa/gPgP9Icq+plFUquHG80IF3D
        lcxnAVXtVxLHriEyYhvAyACyNxSA43/lXVkj0I9/hrjVZagbWxt/tXj0Og+HJpxq
        PjbJmbMc9/vNc4KQ6FgHAmCmY4uSiEUKFl8yCTpjuPWTY8RAw2vx0d0dSasBDgwc
        VwIDAQAB
        -----END PUBLIC KEY-----
      rsa_key

      def sign! doc
        str = doc.except(:sign).stringify_keys.sort.to_h.to_json
        private_key = OpenSSL::PKey::RSA.new(channel_key)
        doc.merge(sign: Base64.strict_encode64(private_key.sign('sha256', str)))
      end

      def verify doc
        str = doc.except(:sign).stringify_keys.sort.to_h.to_json
        JL_PUBLIC.verify('sha256', Base64.strict_decode64(doc[:sign]), str)
      end

    end
  end
end
