#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class CiticAli < self

      RSA_KEYS = {
          pooul_rsa_private: OpenSSL::PKey::RSA.new(<<~rsa_key),
            -----BEGIN RSA PRIVATE KEY-----
            MIICXQIBAAKBgQDKs8tcdYpfIdLEQoN7X3lwIxLowIhQUl3Dt2MIDIzr7m89T8sQ
            Ok8UZi35FNOIX4fKTVhz4dVSzjogJqrbtK8jCFN9aYhNTQsNnPR1/C19fmggxgoA
            wOlGYlWdv5i4dVuoHMPoAaaVNW7xQcdti/nEZ8hxvXFipPDroBji7q3I7QIDAQAB
            AoGAJLNtDK6TgSoEmVhZqgrdV/phwBasF67yHy+jFKABG+6t4XIDGEsWamEdzc2B
            h12UnoJmk4S+NSH10EBwCxup4eEEwTnG2N/1O4lGmN+8sX+kzl4DxkcBz2SIuTFX
            ZpSPvpkv1Fua1uzuHxfkHMIQTpz4zEC0zOM6PsmNhn+pZdkCQQD7/+PvP1ZZP4a4
            pns/rztCVbqRZ6TZNevOZiN3GsbE+ZOpB861K76P1QS2AGkLVrrtbPDUA/vjj+eg
            Kb2eMyVjAkEAzeuQMHTVJlHQ4Wko5eHGkFWUyculU7MLDDsfdEZe2wG/V9oCs34b
            Nv01S0mdM4Htcm5KNdITWUfF/+1rMHcRbwJAVBjmiV46w9gGbrLoaK1i+lU/yOys
            v+xVwHCnn0TpVqzvkTZQzndFxhxR0Sc75xPPmBKGIEsgEaZhpzqm1Be/fwJBAKaE
            CsFkeMjX+FWPOCdM/8jPq9XS/ApHCnQFi1X3YdUwAI8GGJEVNOSutV4AVULFmkGi
            thf3nPXheFeQodE7N7kCQQCyMWH2tD7du+WVUwUjw7cwKnqrXHeXhIHYyR+qLyIv
            67qe0FC3zeKhG2fK2R1nF/2/ezcTBg4WoarBmNB81iS+
            -----END RSA PRIVATE KEY-----
          rsa_key

          alipay_rsa_public: OpenSSL::PKey::RSA.new(<<~rsa_key),
            -----BEGIN PUBLIC KEY-----
            MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDDI6d306Q8fIfCOaTXyiUeJHkr
            IvYISRcc73s3vF1ZT7XN8RNPwJxo8pWaJMmvyTn9N4HQ632qJBVHf8sxHi/fEsra
            prwCtzvzQETrNRwVxLO5jVmRGi60j8Ue1efIlzPXV9je9mkjzOmdssymZkh2QhUr
            CmZYI/FCEa3/cNMW0QIDAQAB
            -----END PUBLIC KEY-----
          rsa_key

          pooul_rsa_test: OpenSSL::PKey::RSA.new(<<~rsa_key),
            -----BEGIN RSA PRIVATE KEY-----
            MIICXAIBAAKBgQCV11fPK9xQnspo29lb8rmYhbjDk9efSvCQkubNNZqEcXxaN1NS
            LYXXgsF9pAoRe7e13ZDfKvAIc/0hDTY+WUDRltK1VfI7L92S4ovXaBwwo5TdyEEl
            i9L2qJ+ORYFGoMCJ5a3ofpMAv+huYzv5qBdtV+8HRhf5b7J6ERnaSVvRdQIDAQAB
            AoGAI6mjHo3D2/RPHHHm47l7bs+0z+eqFCGT6/TqtcCiTA9ul1I/pHltN4PJZYvb
            UZnueXyIdHUVuA1TG8C3PlOj12EdFtAUAql+uLAu+CG4eU/PUAEUt4KapEPKgFnB
            kxQgcR0uUmVDK/TGyQ9rvDvd0nSzBUfsm9c9IF4yFvUAF2kCQQDHnapEyQphNN8e
            udSYvoV1AtXVKI73I//qq3OKOxrv2Jk9GA5Ik6tL52SWqdQ9qsV2xFxVWJEFrGTf
            YSspHn3/AkEAwCpxKmO84OMHWslwROa6TziFZjNUpaa+TyhTg5rHcwGnf5i3D/5U
            PU5PcySubsGiOaNMhWE8009Ba5V6IQKYiwJAY51RuCvfiyz4X3v7FRKWxRLaJRqt
            ZbXIY5KWARiH08NyjWNw1VUj+agKsYkkynVrP160eT7OeFdUq4jxIf7+fwJAW4Ha
            cb0c7Fov3mOeOrFEdwULQSegX2GPrlIdssW5xGI9SN2IDu2lX6wy2TnWdpdukNPa
            VImBVX6gQILlrWJ3EQJBAMA4TG2A9PGdDES2D2lwHhIsKWTNcN3o6BeIK1yulJHJ
            +2u3FoPBLFb5DumAwRqynAtQ2YASFDbK3a+PWJ/KJgI=
            -----END RSA PRIVATE KEY-----
          rsa_key

          pooul_rsa_public: OpenSSL::PKey::RSA.new(<<~rsa_key)
            -----BEGIN PUBLIC KEY-----
            MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDKs8tcdYpfIdLEQoN7X3lwIxLo
            wIhQUl3Dt2MIDIzr7m89T8sQOk8UZi35FNOIX4fKTVhz4dVSzjogJqrbtK8jCFN9
            aYhNTQsNnPR1/C19fmggxgoAwOlGYlWdv5i4dVuoHMPoAaaVNW7xQcdti/nEZ8hx
            vXFipPDroBji7q3I7QIDAQAB
            -----END PUBLIC KEY-----
          rsa_key
      }


      def post_content_type
        Hash.new(:qstr)
      end

      def resp_content_type
        Hash.new(:json).merge(
            :notify => :qstr,
        )
      end

      def sign_key
        RSA_KEYS[:pooul_rsa_private]
      end

      def verify_key
        RSA_KEYS[:alipay_rsa_public]
      end

      def rsa_verify?(doc, key_name = sign_key_name)
        sign = doc.delete(key_name)
        verify_key.verify('sha1', Base64.strict_decode64(sign), doc.to_signing_str)
      rescue
        false
      end

      def signature(doc)
        Base64.strict_encode64 sign_key.sign('sha1', doc.to_signing_str)
      end


      def validated_resp_doc(resp_body, act)

        #puts 'aa', resp_body, 'bb', '|||', act, '--', resp_content_type[act], 'gg'
        #puts "resp_body is #{resp_body}"
        doc = case resp_content_type[act]
                when :json, nil
                  Json(resp_body)
                when :xml
                  Hash.from_simple_xml(resp_body)
                when :qstr
                  Hash.from_qstr(resp_body)
                when :hash
                  resp_body
              end
        # doc
        if !doc[:sign] && doc[:return_msg]
          return doc
        end
        resp_sign_ok?(doc) ? doc : nil
      end

      def resp_sign_ok?(doc)
        true
        # rsa_verify?(doc)
      end
    end
  end
end
