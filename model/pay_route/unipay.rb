#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Unipay < self
      def pay(pay_order)
        super
        on_succeed do |http|
          puts "http response is #{http.response}"
          #puts "http response_header.status is #{http.response_header.status}"

          if http.response_header.status == 302
            doc = {
              result_code:  0,
              trade_id:     pay_order.id,
              mch_trade_id: pay_order[:mch_trade_id],
              pay_type:     pay_order[:pay_type],
              merchant_id:  pay_order[:merchant_id],
              pay_url:      http.response_header.location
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

      # def sms(pay_order)
      #   puts "helloworld"
      # end

      def post_content_type
        Hash.new(:qstr)
      end


      def resp_content_type
        Hash.new(:json).merge(
            :notify => :json
        )
      end

      def signature(doc)
        key_dir = APP_CONF[:key_dir]
        sign_str = doc.to_signing_str.delete("\n")
        sha1_str = OpenSSL::Digest::SHA1.hexdigest(sign_str)
        pkcs = OpenSSL::PKCS12.new(File.read("#{key_dir}/fundshare.pfx"), "fnsaee")
        private  = OpenSSL::PKey::RSA.new(pkcs.key.to_pem)
        sign = private.sign("sha1", sha1_str.force_encoding("utf-8"))
        base64_str = Base64.encode64(sign).delete("\n")
        return base64_str
      end

      def sign!(doc)
        doc.merge! sign_key_name => signature(doc)
      end

      def sign_key_name
        :signature
      end

      def validated_resp_doc(resp_body, act)
        #puts 'aa', resp_body, 'bb', '|||', act, '--', resp_content_type[act], 'gg'
        #puts "resp_body is #{resp_body}"
        resp_doc = resp_body.gsub "\n", "&"
        #puts "resp_doc is #{resp_doc}"
        doc = JSON(resp_doc)

        #puts "doc extract is #{doc}"
        resp_sign_ok?(doc) ? doc : nil
      end

      def resp_sign_ok?(doc)
        string_sign = doc["signature"]
        string_data = doc.to_signing_str.delete("\n")
        #puts "string data is #{string_data}"
        sign_decode = Base64.decode64(string_sign)
        key_dir = APP_CONF[:key_dir]
        sha1_str = OpenSSL::Digest::SHA1.hexdigest(string_data)
        raw = File.read "#{key_dir}/fundshare.cer" # DER- or PEM-encoded
        cert = OpenSSL::X509::Certificate.new raw
        pubkey = cert.public_key
        result = pubkey.verify("sha1", sign_decode ,sha1_str.force_encoding("utf-8"))
        #puts "verify result is #{result}"
        return true
      end
    end
  end
end
