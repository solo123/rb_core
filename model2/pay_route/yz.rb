# frozen_string_literal: true

module Ns
  class PayRoute
    class Yz < self

      # 云卓

      def basic_info
        {
          _id: _id,
          channel_mch_id: channel_mch_id
        }
      end

      DEV_ID = 'NJUiQmQr'

      AES_KEY = '4e4a5569516d517264724d484d526143'

      PRI_KEY = OpenSSL::PKey::RSA.new(<<~rsa_key)
        -----BEGIN RSA PRIVATE KEY-----
        MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCrvOZ90T7zJz9t
        3o4myyrij04jm4KOGpH4+c18fvKwbntR+KSXLHzi3tTqdeHLfhAiv/PucOcPJtVp
        i19AevvBpCSThg6LpQup6yVM+IIX8pHaclSBT5QgSC6A4G6OOc/k0g5HGiiiyiP0
        RS1cS9qJbHb7Cd0/iyW/pkIO3lsFn5eWS96E7SQmwC2MlsPSxupRbACgdbdHwPY+
        siaxaaJEbltMO7/7EZJun+tOSlJw+kXfuyhHPpwopgdtF9KlGNCEjzd9aDQv90zZ
        uwWjKn3E6ZLXK4bah9vtKAkb6d2NsRcxLJBe5GEp+R+Eo+Eo14FdixB8Lxiex4p5
        PdiflpCXAgMBAAECggEAZxmQhhgIYpE9Uwg47rEpnbnKfzXsusLYv0+4PPU5XRH2
        ls9egCMFFm4QBHGgjDmyFiqGlq7RCBeYJzS0ilFKsoWIL8hbExqSVgAE9KB7+UR2
        q13XvYm4s2iiAly6AkhStlwkliruGkygKRUeljoziCzFgQ/68xrmHpgBMEvs+QJK
        QBhjsw+E9mYFPfiziwD80wj81yDeC1VR0ZfoWC4YDuzjBgeYp8WEflpbe6Ip7qpE
        N3Rr1n6b8xTdDq2Ga6hlX7rzkiENNcvLXU06JGLowZLpJjVWjMQYdF5FbIDZEqGu
        /ReGY3nAz2SEm0z6iIdvlOJTHL3xTAx8YRpd1LWfgQKBgQDcK8R+hhgxROHBNmAZ
        TZcfuT8jkJar02SOKxtbqMIwyhvaUd+uFGW5iTDwTeT9Jeqin5a72j1O1c5lHZlB
        mko9mnBPKfYCdgDXvvGlaKaB2CNgSpBPOyyaTvU2xBn5S/yV1Vo6ORipn3SKV07f
        RrxKJLST7dks/rstWRdWA8KKJQKBgQDHr25CqrEwDxWGO8idYO2HNfbVJipH3Izw
        aYS3xfvEyHmICc1zjtEJsohRlHOp7VZOzuvfL2jferXMWMuSpe9BwxQPEqlFdlal
        JJ70rNg5vEnS0LPOxc6SxEIPzORdT5XjH5rtwq9EjAt61s77tH6V4SrC8Es1yen0
        GNGrbL/NCwKBgA6QOpQf7JO9ua0dGqgx0LBBgaKpmr3M4tbglROwCwBNLiB3z/Lk
        2IG4SGtsy5vPGUEei0rruahwThG0LoH/Ya/HemxSGzq4cX/T2ooVbQYjtNtWs0r6
        YA3o8SFpQUqTMyb6ENjPFAmMSZopAkeUlznUSbmLPxVR2DG8teVzpDedAoGASCdi
        3yIQjn4U2AFIN13r1lywiUqWIotWPhTSyRj4JZ4PFBH+tA/aBvgE+/15YeCJvEZW
        wrm92mrbwDAhtybQcmHMILosghYFrvyxl1XRd+NKhau2HTQqtavG9zChH/p+/afQ
        8rLTZCB6kXOHLTqGNyA6tF/hvVjtea9yK9BK6gsCgYEAwwD2bnETTPGqdQ+TZxvR
        pA0lRMDGmHUVdtmPBgUapSpT3oTHPQtDntos7dUmLDjhlkyjTyUB1Ze+fzWfLWv9
        uOAVRWXrw/g9PtqIlvErQFjjumTrt1wI7j2KSqp0pTUmYGXLwhdcvCHlzpRydeHf
        892VLa8UiwWoOPEKOvmTFbE=
        -----END RSA PRIVATE KEY-----
      rsa_key

      PUB_KEY = OpenSSL::PKey::RSA.new(<<~rsa_key)
        -----BEGIN PUBLIC KEY-----
        MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAtCpRPLPEBBdXMvyc2jlB
        D8b1x0pd9b0xB9HonK4UbnEiASvVUA9pKq8P/Niy0zQ9jLW/h9Eqww04Qr17PzU3
        gG7n8NCebrgOPTiLGppPC5CHwuBVuNEslW7ARrPhZHJRVL7DGG5/BhvU9KEemMnj
        nZqvuIC6UHQ8p/5LmZg0BF1sZzjKRm/h5DAePFk3Uh4ZXh53HcQS9krxkFR7x1Oz
        ax/aDjQfbJARgrGfOePMJ9wTWk6AtlBlzeNd+9UY5m3nMaFsA9GpX+zVb8OBw/56
        G+cMmIBrDm57Gt26bDqALmCFUDelfvCFXFh5JAO44W0+z8rcaofvdAB7ceQWrRHB
        UwIDAQAB
        -----END PUBLIC KEY-----
      rsa_key

      def sign! doc
        encrypt_data = PayRoute::Yz.encrypt(doc.to_json)
        sign_data = PayRoute::Yz.sign(Base64.strict_decode64(encrypt_data))
        # 格式固定如下
        {
          devId: DEV_ID,
          content: encrypt_data,
          signature: sign_data
        }
      end

      def self.sign data
        digest = OpenSSL::Digest::SHA256.new
        Base64.strict_encode64(PRI_KEY.sign(digest, data))
      end

      def self.verify data, signature
        digest = OpenSSL::Digest::SHA256.new
        PUB_KEY.verify(digest, Base64.strict_decode64(signature), Base64.strict_decode64(data))
      end

      def self.encrypt data
        cipher = OpenSSL::Cipher.new('AES-128-CBC')
        cipher.encrypt
        cipher.key = [AES_KEY].pack('H*')
        # cipher.iv = ['00000000000000000000000000000000'].pack('H*')

        encrypted = cipher.update(data) + cipher.final
        Base64.strict_encode64(encrypted)
      end

      def self.decrypt encrypted
        cipher = OpenSSL::Cipher.new('AES-128-CBC')
        cipher.decrypt
        cipher.key = [AES_KEY].pack('H*')
        # cipher.iv = ['00000000000000000000000000000000'].pack('H*')

        cipher.update(Base64.strict_decode64(encrypted)) + cipher.final
      end

    end
  end
end
