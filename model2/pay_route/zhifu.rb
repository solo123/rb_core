# frozen_string_literal: true

module Ns
  class PayRoute
    class Zhifu < self

      # 智付

      def basic_info
        {
          _id: _id,
          sp_mch_id: '604014010000',
          channel_mch_id: channel_mch_id,
        }
      end

      # Platid = '604014010000'
      # Mchid = '604014010001' # 平克文化
      SIGN_PRIVATE = OpenSSL::PKey::RSA.new(<<~rsa_key)
        -----BEGIN PRIVATE KEY-----
        MIICdwIBADANBgkqhkiG9w0BAQEFAASCAmEwggJdAgEAAoGBAMay9UpUjtHM1GnY
        rraXcuCkCL8GPgeA31TJ9ALn8dwuPyeApYi//2gHoNXwyiBizLjef4de75o23orx
        dlhK5LRvnS+f0dzjdEe3AXkNU8eqKutzhwr3a4VWur+DyspJ3WPXq7wsjkBICFGc
        TEcJso5yubjFb3VOwECBGQy9K+p9AgMBAAECgYAsw/LJXUWT9M7CTgQGtRY3kB08
        VD6zWBB4vMsRwInX7j9iOfSRW5hCKr3MlWQkab3vxIj8yaG3n7cBnKbp+22M53PC
        UeQerYyvR2ym6Cvf82qFSWmaUbeTGcvC5LEoD/B2GlpR1R4bJ7UmGdHLv1/LlA5J
        FeiY5UE9An7863dCIQJBAO6DKNh/X2JcTLeCI7o1dLQe+udTaX88njWQwXS2cr97
        NK7M2IzPs4LgGUuom5ulppXNPpYanVjJVzPjx4CVx9UCQQDVRIJfQAhNl7b17Yeg
        S4Xcf8gvbSWDLXMYYDtk2eYYKsUw8Wc7QKtJ7bTft36tQaZPOF1UobC6DvAIkNgZ
        /lQJAkEAx1WuqWGqYhYpt6R4H4PViUPrBbHclY4f2zyjsdtZg1aA7SYeRXDA4jxQ
        Z77+bdK/qqriB6kun6mFy8QuU/TaEQJAImB8s2Xa8Mb30wSKzCfgV/6xAhQR6+cz
        mkZIzKTjFhou1wjSnxZ5hd0vPrCRVtQyPqrTQIUfu54UywyuCOKaIQJBANbnwFvE
        8GVEICCim1s9SbYHN8k29mJIm26z1/AzI4Tv2BclGUC/PWLRkAGaSE6CUjtRwZa8
        IQF+vmE78XPn5gc=
        -----END PRIVATE KEY-----
      rsa_key

      SIGN_PUBLIC = OpenSSL::PKey::RSA.new(<<~rsa_key)
        -----BEGIN PUBLIC KEY-----
        MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCxPC8OOMnfOn4X7fvDZQazvFjy
        mbsu8n7lUJsmQ5doN8cCukvjDMhdBl9noDRu0cLm+8tNw5GF1yBCxqo4n8RPL5az
        Ums+Buv9SIb/SB2atB2eKDWNROQgMbICc9/vOnXXJxAupv0re8nhbgf5xyvdAT14
        mwblH2ay7erFeDYyhQIDAQAB
        -----END PUBLIC KEY-----
      rsa_key

      ENCRYPT_PUBLIC = OpenSSL::PKey::RSA.new(<<~rsa_key)
        -----BEGIN PUBLIC KEY-----
        MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCrmgfhQZnRROWWTo/ve/3hOuh3
        YegNQfNgDkfCEsRMjBE1WLqwGxC/z3i5Seyn8340YctA1NNux0sgmjpZczHCEDPY
        ZMtU3He43Yqd20Honl4M04SICIyJE50rw699+IvZv6Gkd8AZyA7fLxOSdj72ymm8
        QKDzdQIFqlzV13LzpQIDAQAB
        -----END PUBLIC KEY-----
      rsa_key

      def sign! doc
        doc[:sign] = Base64.strict_encode64(SIGN_PRIVATE.sign('md5', doc.to_signing_str(except: %w[sign sign_type])))
        doc[:sign_type] = 'RSA-S'
        doc
      end

      def verify doc
        SIGN_PUBLIC.verify('md5', Base64.strict_decode64(doc[:sign]), doc.to_signing_str(except: %w[sign sign_type]))
      end

    end
  end
end
