
module Ns
  class PayRoute
    class Ddy < self

      def basic_info
        {
          channel_mch_id: channel_mch_id,
          channel_key: channel_key,
        }
      end

      Url = 'https://www.infoulink.com:60010'
      AgentMerchantId = '11275279386'
      PublicKey = OpenSSL::X509::Certificate.new(File.read('cmbc/ddy/prod.cer')).public_key
      PrivateKey = OpenSSL::PKey::RSA.new(File.read('cmbc/ddy/prod.pem'))
      # Url = 'https://test.infoulink.com:60010'
      # AgentMerchantId = '10405957629'
      # PublicKey = OpenSSL::X509::Certificate.new(File.read('cmbc/ddy/test.cer')).public_key
      # PrivateKey = OpenSSL::PKey::RSA.new(File.read('cmbc/ddy/test.pem'))

      def sign doc, key
        str = (doc.stringify_keys.reject {|k, v| v.blank? }.sort.map {|arr| arr.join('=') }.join('&') + '&key=' + key).upcase
        sign = PrivateKey.sign('md5', str.force_encoding("utf-8"))
        # signature = sign.unpack('H*').first
        # return signature
        Base64::strict_encode64(sign)
      end

      def encrypt message
        bytes_array = message.unpack("C*")
        input_length = bytes_array.length

        encryt_str, offset, i = "", 0, 0
        begin
          encryt_bytes = bytes_array[offset, 245]
          encryt_str << PublicKey.public_encrypt(encryt_bytes.pack("C*")) # 加密
          offset = (i += 1) * 245
        end while input_length - offset > 0

        Base64::strict_encode64(encryt_str)
      end

      def verify sign, body, key
        body = JSON.parse(Base64::decode64(body))
        str = (body.stringify_keys.reject {|k, v| v.blank? }.sort.map {|arr| arr.join('=') }.join('&') + '&key=' + key).upcase
        PublicKey.verify('md5', Base64::decode64(sign), str)
      end

      def decrypt message
        bytes_array = Base64::decode64(message)
        input_length = bytes_array.length

        decryt_str, offset, i = "", 0, 0
        begin
          decryt_bytes = bytes_array[offset, 256]
          decryt_str << PrivateKey.private_decrypt(decryt_bytes) # 解密
          offset = (i += 1) * 256
        end while input_length - offset > 0

        decryt_str
      end

      def sign! doc
        content = doc[:business_content]
        content[:sign] = sign(content[:body], doc[:merchant_trans_id])
        content[:body] = Base64::strict_encode64(content[:body].to_json)
        doc[:business_content] = encrypt(content.to_json)
        doc
      end

      def format_resp resp_body
        r = Json(resp_body)
        if r[:business_content].blank?
          # Debug.log(title: 'ddy_resp_decrypt_err', resp: r)
          # app_raise :ddy_resp_decrypt_err
          # return
          return { business_code: r[:code], business_msg: r[:msg] }
        end
        content = decrypt(r[:business_content])
        content = Json(content)
        if verify(content[:sign], content[:body], r[:merchant_trans_id])
          Json(Base64::strict_decode64(content[:body]))
        else
          app_raise :ddy_resp_verify_err
        end
      end

      def single_apply bc
        doc = {
          version: '1.0',
          merchant_id: channel_mch_id,
          agent_merchant_id: AgentMerchantId,
          merchant_trans_id: SecureRandom.hex(12),
        }
        trade_no = SecureRandom.hex(12)
        content = {
          body: {
            trade_no: trade_no,
            drawee_acc_no: bc.account_num,
            drawee_acc_name: bc.owner_name,
            # drawee_party_id: '305100000013',
            drawee_phone_num: bc.contact_mobile,
            drawee_cert_type: '1',
            drawee_cert_no: bc.idcard_num,
            start_date: Time.current.strftime('%Y%m%d'),
            end_date: (Time.current + 99.years).strftime('%Y%m%d'),
            # limit_amt: "1234",
            postscript: '签约',
            acct_type: '1',
            # extend_data: '',
          }
        }
        doc[:business_content] = content
        url = Url + '/api/white/single_sign'
        doc = sign!(doc)
        resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
        content = format_resp(resp.body)
        if content[:business_code] == 'E_0000' && content[:business_status] == '1' && content[:protocol_id].present?
          bc.update(ddy_protocol_id: content[:protocol_id])
        end
        content.merge({ trade_no: trade_no })
      end

      def single_sms_confirm bc, trade_no, code
        doc = {
          version: '1.0',
          merchant_id: channel_mch_id,
          agent_merchant_id: AgentMerchantId,
          merchant_trans_id: SecureRandom.hex(12),
        }
        content = {
          body: {
            trade_no: trade_no,
            phone_code: code,
          }
        }
        doc[:business_content] = content
        url = Url + '/api/white/single_sms_confirm'
        doc = sign!(doc)
        resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
        content = format_resp(resp.body)
        if content[:business_code] == 'E_0000' && content[:business_status] == '1' && content[:protocol_id].present?
          bc.update(ddy_protocol_id: content[:protocol_id], ddy_sign: true)
        end
        content
      end

    end
  end
end
