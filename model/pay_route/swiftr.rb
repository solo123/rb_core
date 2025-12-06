#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Swiftr < self

      RSA_KEY_SWIFT = {
          rsa_swift_public: OpenSSL::PKey::RSA.new(<<~rsa_key),
            -----BEGIN PUBLIC KEY-----
            MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAqNxzebovJ6R+LF0jFyJD
            4vgdvj+Apmb5h+pW3T0EtDzWZAr7tyiSAtNedYvRjJCqN5cYw0rIwGMZFbD3lQHb
            JGC+IvpqXwPB8AWqRAwItI82fo2+AyHkq11yE27IgOjSrKofgg3GWJ6SSQonYuXZ
            0c09chXXiZPKYe0zRbvq83kAVsYDu1sMwi8mfiVff6CIALsehs1MOjmdLW40N1Ci
            cVmJaWuh2yee+sj1/0xMOlV1LyJq63hShBD7T93qpGbHoNkpdz+BFc2byrhv1idb
            B4DRbUiKynzj3FX2Nz8Dv9TFQv8p2Z8dIOst890atv3P8DO7a9FI8I1reLvFDdyP
            awIDAQAB
            -----END PUBLIC KEY-----
          rsa_key
      }


      KEY_TEMPL ={
          public: "-----BEGIN PUBLIC KEY-----\n%s\n-----END PUBLIC KEY-----",
          private: "-----BEGIN RSA PRIVATE KEY-----\n%s\n-----END RSA PRIVATE KEY-----"
      }


      def sign_key
        RSA_KEY_SWIFT[:pooul_rsa_test]
      end

      def post_content_type
        Hash.new(:xml)
      end

      def resp_content_type
        Hash.new(:xml)
      end


      def build_rsa_key(content, type: 'private')
        s = content.chars.each_slice(64).map {|e| e.join }.join "\n"
        rsa_key_str = format(KEY_TEMPL[type.to_sym], s)
        OpenSSL::PKey::RSA.new rsa_key_str
      end


      def signature(doc)
        sign_key = build_rsa_key(self.channel_key)
        #puts "signkey = #{sign_key.to_s}"
        sign = Base64.strict_encode64 sign_key.sign('sha256', doc.to_signing_str)
      end



      def verify_key
        RSA_KEY_SWIFT[:rsa_swift_public]
      end


      def resp_sign_ok?(doc)
        #puts "doc from sb is #{doc[sign_key_name]&.upcase}, our sig is #{signature(doc)}"
        rsa_verify?(doc)
      end


      def rsa_verify?(doc, key_name = sign_key_name)
        sign = doc.delete(key_name)
        res = verify_key.verify('sha256', Base64.strict_decode64(sign), doc.to_signing_str)

        puts "verify result is #{res}"
        return res
      rescue
        false
      end

    end
  end
end
