#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Cmbc < PayRoute
      def pay(pay_order)
        super

        on_succeed do |http|
          if http.response_header.status == 302
            doc = {
                result_code: 0,
                trade_id: pay_order.id,
                mch_trade_id: pay_order[:mch_trade_id],
                pay_type: pay_order[:pay_type],
                merchant_id: pay_order[:merchant_id],
                pay_url: http.response_header.location
            }
            receivers.notify(data: doc)
            next
          end
          resp_doc = validated_resp_doc(http.response, __method__)
          if resp_doc.nil?
            receivers.notify 'resp_validate_err'
            next
          end

          # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
          r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id
          receivers.notify tran_doc.resp_translate(r)
        end
      end


      def validated_resp_doc(resp_body, act)

        #puts 'aa', resp_body, 'bb', '|||', act, '--', resp_content_type[act], 'gg'
        #puts "resp_body is #{resp_body}"
        doc = Json(resp_body)
        puts "cmbc doc is #{doc}"
        if doc[:businessContext] && doc[:businessContext] != ""
          puts "POINT1"
          dec_doc = decrypt_doc(doc[:businessContext])
          result_doc = JSON(dec_doc["body"]).symbolize_keys

          result_doc.merge!(channel_no: doc[:gateSeq])
          puts "dec_doc is #{result_doc}"
          return result_doc
        elsif doc[:context] && doc[:context] != ""
          puts "POINT 2"
          puts doc[:context]
          dec_doc = decrypt_doc(doc[:context])
          puts "dec doc is #{dec_doc}"
          result_doc = JSON(dec_doc["body"]).symbolize_keys
          puts "dec_doc is #{result_doc}"
          return result_doc
        else
          return doc
        end

      end

      def post_content_type
        Hash.new(:json)
      end


      def resp_content_type
        Hash.new(:json).merge(
            :notify => :json
        )
      end


      def resp_sign_ok?(doc)
        true
      end


      # def signature(doc)
      #   #upcase!
      #   cleared_doc = doc.reject { |k, v| k == :retcode || k == :retmsg || k == :sign_type }
      #   #digest_md5(cleared_doc.to_signing_str + "&key=#{share_key}")
      #   digest_md5(cleared_doc.to_signing_str_nanyue + "&key=#{share_key}").upcase
      # end

      def sign!(doc)
        u = {:businessContext => signature(doc)}
        return u
      end


      def signature(params)
        key_path = APP_CONF[:key_dir]
        jar_path = Dir.glob("#{key_path}/java_lib/*.jar").join(':')
        jar = Rjb::load(jar_path, ['-Djava.awt.headless=true', '-Xms16m', '-Xmx32m'])

        su = Rjb::import("cfca.util.SignatureUtil2")
        str = Rjb::import('java.lang.String')
        ku = Rjb::import("cfca.util.KeyUtil")
        mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")
        jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
        xc = Rjb::import("cfca.x509.certificate.X509Cert")
        eu = Rjb::import("cfca.util.EnvelopeUtil")
        sm2_path = str.new_with_sig('Ljava.lang.String;', "#{key_path}/pooul.sm2")
        #sm2_path = str.new_with_sig('Ljava.lang.String;', "#{key_path}/cust0001.sm2")
        # sm2Pass = str.new_with_sig('Ljava.lang.String;', '828572')
        #sm2Pass = str.new_with_sig('Ljava.lang.String;', '123123')
        sm2Pass = str.new_with_sig('Ljava.lang.String;', '123456')
        custPrivateKey = ku.getPrivateKeyFromSM2(sm2_path, sm2Pass)

        jc.getInstance().initialize(jc.JSOFT_LIB, nil)
        session = jc.getInstance.openSession(jc.JSOFT_LIB)
        puts "json is #{params.to_json}"
        params_str = str.new_with_sig('Ljava.lang.String;', params.to_json).getBytes("UTF8")

        su_instance = su.new

        sign_str = su_instance.p1SignMessage(mechanism.SM3_SM2, params_str, custPrivateKey, session)
        puts "sign_str is #{sign_str}"


        encrypt_raw = {}
        encrypt_raw[:sign] = sign_str
        encrypt_raw[:body] = params.to_json
        puts "enc is #{encrypt_raw}"

        params_with_sign_str = str.new_with_sig('Ljava.lang.String;', encrypt_raw.to_json).getBytes("UTF8")
        cert = File.read(File.expand_path("#{key_path}/cmbcTest.cer", __FILE__))
        xc_instance = xc.new(cert)
        encrypt_str = eu.envelopeMessage(params_with_sign_str, mechanism.SM4_CBC, [xc_instance])
        puts "encrypted message is #{encrypt_str}"
        return encrypt_str

      end


      def verify? params, signature
        key_path = ENV['key_dir']
        key = File.read(File.expand_path("#{key_path}/public.pem", __FILE__))
        rsa = OpenSSL::PKey::RSA.new(key)
        return rsa.verify('sha1', signature, Base64.strict_decode64(params))
      end

      def decrypt_doc context
        puts "context is #{context}"
        key_path = APP_CONF[:key_dir]
        jar_path = Dir.glob("#{key_path}/java_lib/*.jar").join(':')
        jar = Rjb::load(jar_path, ['-Djava.awt.headless=true', '-Xms16m', '-Xmx32m'])

        str = Rjb::import('java.lang.String')
        #sm2_path = str.new_with_sig('Ljava.lang.String;', "#{key_path}/cust0001.sm2")
        sm2_path = str.new_with_sig('Ljava.lang.String;', "#{key_path}/pooul.sm2")
        encrypt_str = str.new_with_sig('Ljava.lang.String;', context).getBytes("UTF8")

        cert_util = Rjb::import("cfca.util.CertUtil")
        custPublicKey = cert_util.getCertFromSM2(sm2_path)

        ku = Rjb::import("cfca.util.KeyUtil")

        #sm2Pass = str.new_with_sig('Ljava.lang.String;', "123123")
        sm2Pass = str.new_with_sig('Ljava.lang.String;', "123456")
        custPrivateKey = ku.getPrivateKeyFromSM2(sm2_path, sm2Pass)

        jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
        jc.getInstance().initialize(jc.JSOFT_LIB, nil)
        session = jc.getInstance.openSession(jc.JSOFT_LIB)


        eu = Rjb::import("cfca.util.EnvelopeUtil")
        raw_str = eu.openEvelopedMessage(encrypt_str, custPrivateKey, custPublicKey, session)
        puts "doc return is #{raw_str}"
        return JSON(raw_str)

      end


      def sign_key_name
        :signature
      end

    end
  end
end
