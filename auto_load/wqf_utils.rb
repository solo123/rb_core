# frozen_string_literal: true

module Ns
  module WqfUtils

    module_function

    # 微企付测试环境
    # Url = 'https://dev-api-business.tenpay.com/v3'
    # Enc_Url = 'http://119.23.228.201:8099'
    # Platform_Id = '4010020301331200'
    # Serial_No = '654BC44757E7AA4DBF36ED4095B043C9DB52275E'
    # Tbep_Serial_No = '599C33ACF19DF4856E649561771A3439B69178CB'
    # Tbel_Public_Key = OpenSSL::PKey::RSA.new(<<~rsa_key)
    #   -----BEGIN PUBLIC KEY-----
    #   MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAvhE1WyrZsqC4p9JabaQ/
    #   0h2xmX6JrucPv4kCwpnZ2bZF83d9T3bv4KAyppJUtRI1wRRgmTYJc0bNbMLXIPLn
    #   ZsCsXSJ6daGTvDq/hTtHxTxPg70YCZ+3gKQpUFUq7kghm1Poj4vA/PD9EhLtLC8c
    #   IX1cnY8gF/die/8BvINPG7EtAP5LfdUKp6zSvj1Io1qOXqBAoNSyL5tIewOzJ00c
    #   u1m1U9nTh8jbxbZHdFXdnz2rXcDvSrEXO4kIKvWb+dKrypvzTrYO+XWcLs2LqQ8n
    #   wv8ngwxgLIiBdy8vZnbc5YqM02k01b99OT1xHKtW7zAHPjuAst4vkcaFc7Ixnzo8
    #   awIDAQAB
    #   -----END PUBLIC KEY-----
    # rsa_key
    # Private_Key = OpenSSL::PKey::RSA.new(<<~rsa_key)
    #   -----BEGIN PRIVATE KEY-----
    #   MIIEvwIBADANBgkqhkiG9w0BAQEFAASCBKkwggSlAgEAAoIBAQDb9r3lWNjZDlwg
    #   hErBAAb1+UsF7TARbb57fqVla9lCNkcNTYlXGz+MmUPf8YGQfCaEv8gNk9c083Xh
    #   /ugs18kuVh0kwjWzjOLadmfMojy7hVZ7u8hYnPn5o8t1NleYGN2sj7enxb6ohX1M
    #   qXAmhTWAAk9yZv1RWPahRU6fjCud9LhtvYoNkIlbbthAECGIMJZWYpwt6qZVX0un
    #   MQ3g/ZGEvxpi/bB0WxogXgV/NQnxqZCCPnN+KT3hU6qxtEj8o8QUZkz1U0EVrQ+w
    #   PU0+C+X54zWX3KOEzXHePfq18W6xs7+umj3t4I2nfYBxlTMVS3sqSYTCIJHknTDm
    #   dV6eHB7bAgMBAAECggEBAINKIgwbXMspjAmIjMnnxz/XvVTbPp6Yf2JctEH1/mZL
    #   2VryVbBdPjAgZufq0We5ApCnm7Om84PScSEkMdZaMeVrVtfS55S02c6Fb+0vRMq0
    #   imsuKSXjBD1h65WZiuzoop9V5MvJ9sPFcYVpeNw1FDrEpkDlgfuk+whFQuluE7ah
    #   +Ap5f/i1FzBTCaZuJPOJiKXfPuLPiofZKOPYuUlBpN6ycR0f0WuTywQPkBSLq9lB
    #   DAjblU4HxJhJ4SLO+JIwhnmchEFYXuS0+b3xRqJFwUehzHAkFQPkGVo2T4RVWuhv
    #   VJ7AdgpOs36O4qY39QQ7xSkrrTkvpKMk/j9tIQsbKikCgYEA/CQt8gmQgEiz0SO9
    #   FcNZafiSekVbPRO1X4TkqUQJg75uolEb26cQSpbHGypqJHRxPV3LEd6Whvg+MfqL
    #   gvj9iIiFsGLLF+NToONxQykdujg1P917/lnGfT7SutdD5WwfX04bG7hBePqPe5P1
    #   2lOciWhTkhbRjsOKxkBl52bsAk0CgYEA31R/7hL0LyBk2bIM0+7/L1rIm59CZMOy
    #   pdwDai69Bu73bsk9LpOMihoCUn+zIYJK7BmwA8jjSt4SrkpgXBdJ5h0vLcgvliYD
    #   jahe0k5jZE+zVsa/7NLaUGuCqtkaUscCDF8g15+oFlYK+8SqF1fmZKBm2bxTPAw+
    #   ScQ6WuVoKccCgYEAgqiY6ojMSb3i+KiFboapigGWnifcrNzOqy3pdFFegNeo6xIO
    #   1pdPGOfjS4+CK1vv5nX5KkxnQo/XYvzLWNaAQ0VDyfCX/8v8ZS4XXk8rKXnBFlRG
    #   0bph4jsw5kNw2q1Z4IBQCeBEhVWKDubQiw+y2X2neNe8RjfMbQmoBO7PtC0CgYEA
    #   jBEEFz299hycA8jesMERPRL0BF5zFp2CWvHNFnhvx3xypQIDpEWX/DlpwXIj191O
    #   vhsyQH1qyFbVYoh1POzCRVeCcnU+Gy6GRf8WUVImlhBCiycl0hNAJvX2ws5c6xOz
    #   Xiz/fRy+IBwg0Vy7zN4tOmk7eE3b6ipHmp4+dymwFZsCgYAdmHuTUt9HezH1GbnJ
    #   7nv1F+777qV24/+OwMUpXi8neInBicojJt+0E+ii+2zxBJLcp3H4h0wv5bp5EcHf
    #   nksHrM2T/3dOYgiP3ZOQgVlnfWQayg6dueVoh7tcc6n1gTDw6LQKzmeST3wBj6mY
    #   MwDsRaVL8Q5F3xownKyhSK0JPA==
    #   -----END PRIVATE KEY-----
    # rsa_key

    # 微企付生产环境
    Url = 'https://api-business.tenpay.com/v3'
    Enc_Url = 'http://119.23.228.201:8099'
    Platform_Id = '4010020005057900'
    Serial_No = '22CD7122EE31280A1C8ED30EF59C05EC32BBFB31'
    Tbep_Serial_No = '4EF4A1A980BE5BD9389EFD44866BABAF215DA38F'
    Tbel_Public_Key = OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAuEpAccyv4aOutSoSg9iT
      SGsKoeq3lld7+6Kc7bXMkSZjKoqiMpb12z33huQ0LKQaL7Ygvx2lCT8KWsng/p1f
      t3KB/WfU8XR13m3i3WE12Hu1u13GIgkc0Co8OSt/prpj1Vhk+Sa4diLGFOxpWz3e
      EqgJrZFtlSr98agPHDHZnZUuosZ5VcRZSMqM5o92GT4uiSedfSfKmfIAvlGe60j6
      w54c3mdvDQBTDhEVg3l35T1V2hvh1q0lqqOBwmrivIv9jsQN1lRONU/ATdAe9bhd
      55WYOBtgQdBgctF3WjZLeZeG4HPf3ki7xeYvnQbnV6ubhcPtaXV1x8RvQ4H8EJiF
      hwIDAQAB
      -----END PUBLIC KEY-----
    rsa_key
    Private_Key = OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PRIVATE KEY-----
      MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDAS29tJc30hrNt
      LX9MlX4ZhTX3fLp1kXH5GNxi2scB7Np0kCYNf+luskZEqnJhMc6/hN76UNQXrkOD
      m77KPzvlS/N017RQ78zeL2UlOtijroe/a3RHn+CLR4PqGCkTb71Pkv3bah0BOHUq
      eH9K6qrec36vGoSMSBltoIDyGcZvKpAOoCdw0CGzZDJXA0cg+YLnsUKYKQCMhIso
      J4lWbUiHXF/7Qm0ZLMzz4oyd3Ue+dB1+Vu33nhWYVXILw4onwO1N1IrWXmMkD0T/
      O9J2ViYkzoiFSRRmbcOwBXONz1RWM42C3mEojBxZHB8bJdX6261B6y9X66iVioAL
      TK2k44IVAgMBAAECggEBAIizl+0iGP4i3F9bHspU5CZEWw8rrmpyEXIiSFpGaX9m
      4A5Jg6PJMSuutOGPwmxyOiZQ0StmVsDW88wV5lZlCbGCgvqnddqr/xpc2yzSXrxO
      ENb2Dt30PG8HUjITJvBYWV6+gpV/JEt/1Vtx+hxKI1qtBHx6/4uyndEfb0utIzJW
      9SqFro88qx6yk+2AWwfZM4d/pfzjoX5h/F65RImGO2UAcygTcKu14S+rI9vdgW8U
      AUXqHbkEajrcndQNe09covk+ktFRW2qiLqi1sxJq1PoQCBi/1JJj7QDYXM/Lr7jS
      L+ouu5Yr/YQUBdLc0Rm2POeNjycPYRpqQ2ng6MqTAGkCgYEA8VXDlp1bbbKCsI2+
      1P2DmgGpOkTcyalQRsf2Wx5Y3nq/qVDshIUhkudt3f2htuW+h9Ci2LXitEeAbQdV
      +tJLolOHvGKCyyR06QS9Dj/XulfvoqhonQm/63HNqm+wnnThI520gDjkuDkxv9MQ
      b40vu8631u3xiadXahDZ4I6pXTcCgYEAy/rLN+exFqBlF3OXgF5oKlN6611536RW
      EQ0MNHqNB57k3p7ISG7oSUhV76f5B0FG/t7L/LYFm3Q/Hof8oq6BmWkLJNo8Hw8q
      kTIWyQDufsNhmE5ERsa8YEnhmNQ5VGPBsGmjZACzbSK7OlR/iWevnwqAT9PpqF22
      m+Jm1HPeoRMCgYEA0nRHBw4cT/Iu08YYV2bon6G5MK4il92FuuPf6x/wwbrrbry6
      NOpgF9qnzcHDh1qcJ5YCnNcoZqw/y1RtXziKanlLUjXZ90rIhPfz4fw8pSzQNdmE
      uQVqjuiEQI/7xoMIXmXFpVd35UtDHhPyLkVCDhY77Ts8uhzrNvyQ86mU+ksCgYBv
      nXMXyzMOs4O9mmW7O216Q6XOJp8qrgzeVappCOok0mBgJLhpUi7O8sL7WYmd261S
      h21Ngfh9gNWNClJGXoDSBjWv267sO+tJ+gOXx2e5e4XqxmD77YFkmujULMSWFeQF
      eTiL3wpPXKLgnx4OfOsPdrqRc962X1kt4WvtMt4OewKBgA9Rh/aGPX2LST/HjlTU
      aXqEXI+JwDLnmL0UrqxGke/aNNoCl9b/km+LwOFB3bmUTgoBNmxPNS1UEt3KKurp
      gXPb65B31M00JXzEXoAPV0Y91E6ba8P1/jM4HUF4JgaYdCKK8s6X5DUqGBvbps54
      mMOU39vshbk2QiZyhxAt5fca
      -----END PRIVATE KEY-----
    rsa_key

    def sign method, url, body
      url_parse = URI.parse(url)
      nonceStr = SecureRandom.hex(6)
      timestamp = Time.current.to_i.to_s
      canonical_url = url_parse.path + (url_parse.query.present? ? ('?' + url_parse.query) : '')
      message = method + "\n" + canonical_url + "\n" + timestamp + "\n" + nonceStr + "\n" + body + "\n"
      signature = Base64.strict_encode64(Private_Key.sign(OpenSSL::Digest::SHA256.new, message))
      data = {
        platform_id: Platform_Id,
        platform_serial_number: Serial_No,
        nonce: nonceStr,
        timestamp: timestamp,
        signature: signature,
        signature_algorithm: 'SHA256withRSA',
      }
      data.to_a.map{ |d| d[0].to_s + '="' + d[1].to_s + '"' }.join(',')
    end

    def verify signature, timestamp, nonce, body
      message = timestamp + "\n" + nonce + "\n" + body + "\n"
      Tbel_Public_Key.verify(OpenSSL::Digest::SHA256.new, Base64.strict_decode64(signature), message)
    end

    def encrypt str
      Base64.strict_encode64(Tbel_Public_Key.public_encrypt(str, OpenSSL::PKey::RSA::PKCS1_OAEP_PADDING))
    end

    def decrypt str
      Private_Key.private_decrypt(Base64.strict_decode64(str), OpenSSL::PKey::RSA::PKCS1_OAEP_PADDING)
    end

    def encrypt_header key, iv
      doc = {
        enc_key: encrypt(key),
        iv: Base64.strict_encode64(iv),
        tbep_serial_number: Tbep_Serial_No,
        algorithm: 'RSA_OAEP_with_SM4_128_CBC',
      }
      doc.to_a.map{ |d| d[0].to_s + '="' + d[1].to_s + '"' }.join(',')
    end

    def get_img m, img_field
      field = img_field.split('.').map(&:to_sym)
      val = m.dig(*field)
      if val.present?
        qn = QiniuNotify.where(key: val).desc(:_id).first # 有些人上传过多次，会有多个同样的key创建，需要取倒数第一个
        return qn[:wqf_key]
      end
      return nil
    end

    # 上传图片
    def upload qn
      url = Url + '/mse-pay/file-uploads'
      # 网络图片，放临时文件夹
      image_url = MyEnv.config[:qiniu_url] + '/' + qn[:key]
      fn = SecureRandom.hex(4) + '.png'
      tmp_path = '/tmp/' + fn
      IO.copy_stream(URI.open(image_url), tmp_path)
      file = File.open(tmp_path, 'rb')

      sm3_resp = HTTParty.post(Enc_Url + '/wqf/sm3', body: { file: file }, headers: { 'content-type' => 'multipart/form-data' })
      sm3 = Json(sm3_resp.body)[:data]
      file.rewind
      doc = {
        file: file, # 图片文件
        meta: {
          filename: fn, # 文件名称，必须以JPG、BMP、PNG为后缀。
          sm3: sm3, # 文件摘要
        }.to_json
      }
      auth = sign('POST', url, doc[:meta])
      # resp = HTTParty.post(url, body: doc, headers: { 'Authorization' => auth })
      resp = RestClient::Request.execute(url: url, method: 'post', payload: doc, headers: { 'Authorization' => auth })
      r = Json(resp.body)
      FileUtils.rm_rf(tmp_path) # 删除临时文件
      if r[:error].blank?
        qn.update(wqf_key: r[:file_id])
        { ret: true }
      else
        { ret: false, msg: [r[:error][:code], r[:error][:desc]].join(',') }
      end
    end

    # 开通
    def open m, bc
      url = Url + '/mse-pay/product-applications'
      key = SecureRandom.hex(8)
      iv = SecureRandom.hex(8)
      enc_doc = {
        legal_person_name: m.dig(:owner, :name),
        name: m.dig(:owner, :name),
        number: m.dig(:owner, :idcard_num),
        mobile_number: m.dig(:owner, :mobile),
        bank_account_name: bc[:owner_name],
        bank_account_number: bc[:account_num],
        key: key,
        iv: iv,
      }
      enc_resp = HTTParty.post(Enc_Url + '/wqf/encrypt', body: enc_doc.to_json, headers: { 'content-type' => 'application/json' })
      enc = Json(enc_resp.body)[:data]
      doc = {
        out_request_no: SecureRandom.hex(12), # 申请单编号
        business_license: {
          business_register_type: m[:license_type] == 1 ? 'ENTERPRISE' : 'INDIVIDUAL', # ENTERPRISE-企业，INDIVIDUAL-个体工商户
          unified_social_credit_code: m.dig(:corporate, :license_num), # 统一社会信用代码须为18位数字、大写字母
          merchant_name: m.dig(:corporate, :full_name), # 营业执照上的商户名称
          merchant_short_name: m.dig(:business, :short_name), # 商户简称
          legal_person_name: enc[:legal_person_name], # 法人姓名
          validity_period: m.dig(:corporate, :preriod).to_a, # 有效期
          photocopy_file_id: get_img(m, 'corporate.license_img'), # 营业执照照片id
        },
        legal_person_id_card: {
          name: enc[:name], # 法人姓名
          number: enc[:number], # 身份证号码
          validity_period: m.dig(:owner, :preriod).to_a, # 有效期
          front_photocopy_file_id: get_img(m, 'owner.idcard_front_img'), # 身份证人像面照片
          back_photocopy_file_id: get_img(m, 'owner.idcard_back_img'), # 身份证国徽面照片
        },
        contact_info: {
          mobile_number: enc[:mobile_number], # 联系人手机号
        },
        payee_accounts: [{
          account_type: bc[:account_type] == 1 ?  'ENTERPRISE_ACCOUNT' : 'PERSON_ACCOUNT', # ENTERPRISE_ACCOUNT:企业账户，PERSON_ACCOUNT:个人账户
          bank_account_name: enc[:bank_account_name], # 户名
          bank_account_number: enc[:bank_account_number], # 账号
          bank_name: bc[:bank_name], # 开户银行行名
          # bank_branch_id: bc[:bank_branch_id], # 开户银行联行号，企业类型必传，和开户支行名二选一，测试:102331002479
          bank_branch_name: bc[:bank_full_name], # 开户支行名，企业类型必传，和开户银行联行号二选一，测试:中国工商银行股份有限公司杭州信息港支行
        }],
        products: [{
          product_name: 'MSE_PAY', # MSE_PAY:小微支付
        }],
        notify_url: {
          server_notify_url: MyEnv.https_prefix + '/web/notifies/wqf_open_cb', # 普通企业开户结果通知url
          web_success_url: m.dig(:wqf_info, :redirect_url), # 前端成功回调url
          web_refresh_url: m.dig(:wqf_info, :redirect_url), # 前端异常回调刷新地址
        },
      }
      puts '微企付进件参数'
      puts doc.to_json
      auth = sign('POST', url, doc.to_json)
      tbel_encrypt = encrypt_header(key, iv)
      resp = HTTParty.post(url, body: doc.to_json, headers: { 'content-type' => 'application/json', 'Authorization' => auth, 'TBEP-Encrypt' => tbel_encrypt })
      # {"request_no":"120202203315420000137000","out_request_no":"beb9e26ad81ccc4fb4139d74"}
      # {"error":{"code":"REGISTER_NOT_FINISHED","desc":"请完成上一个开户流程"},"uri":"/v3/mse-pay/product-applications","trace_id":"1350987e31e86510486640025113692"}
      puts '微企付进件响应'
      puts resp.body
      r = Json(resp.body)
      if r[:error].blank?
        m.partial_update wqf_info: r.merge(bank_card_id: bc.id)
        { code: 0 }
      else
        Debug.log(title: 'wqf_open_err', resp: r)
        { code: 'wqf_open_err', msg: [r[:error][:code], r[:error][:desc]].join(',') }
      end
    end

    # {
    #   "pc_web":{
    #     "url":"https://dev-business.tenpay.com/m/mse-checkout?p=e%3ddev%26oi%3dAPPTMS000000202204257620001883%26pi%3d4010020301331200%26sk%3dAAAAAgAAAPAAAAABAAAAKgAAAABiZk83AAAAAGJmVj8AAABjAAAAAW9yZGVyX2lkJnBsYXRmb3JtX2lkLnsic2NlbmUiOjEwLCJ0IjoiMSJ9Cm9xeTF1NDFEZ0VFUmxqK1RJaUhITHlscGkxTXVWMzlnYUVkMzZZWHhneE52clJieHJ6RlMzNlVGV3RGVTBhYWJ5OHRKV2xSN3Ird1VHNHgzODNOTHlxdXpCSWU1a2ZDb3ROL1JEdmRjMURFM3laTEFXTWtndmVhQ0NUZDM2K2grMkxBeU5hVlozMU80emZ5L1hUajFqb091QldFZTY0Zm96QUQvRHNiZUcvST0%253d%26spi%3d",
    #     "expire_time":"2022-04-25T16:05:19+08:00"
    #   }
    # }
    # 创建开通跳转链接
    def open_links m
      request_no = m.dig(:wqf_info, :request_no)
      url = Url + '/mse-pay/product-applications/' + request_no + '/links'
      auth = sign('POST', url, '')
      resp = HTTParty.post(url, headers: { 'Authorization' => auth })
      r = Json(resp.body)
      if r[:error].blank?
        { code: 0, data: r[:pc_web][:url] }
      else
        Debug.log(title: 'wqf_open_links_err', resp: r)
        { code: 'wqf_open_links_err', msg: [r[:error][:code], r[:error][:desc]].join(',') }
      end
    end

    # {
    #   "request_no":"120202203315420000138000",
    #   "out_request_no":"16d86f5c8f84b17fcded6038",
    #   "ent_id":"100203015973",
    #   "status":"FINISH",
    #   "product_details":[
    #     {
    #       "product_name":"MSE_PAY",
    #       "status":"SUCCESS",
    #       "accounts":[
    #         {
    #           "ent_acct_id":"6103100203015973540001005750"
    #         }
    #       ]
    #     }
    #   ]
    # }
    # 查询开通
    def open_query m
      request_no = m.dig(:wqf_info, :request_no)
      url = Url + '/mse-pay/product-applications/' + request_no
      auth = sign('GET', url, '')
      resp = HTTParty.get(url, headers: { 'Authorization' => auth })
      r = Json(resp.body)
      if r[:error].blank?
        if r[:status] == 'FINISH'
          if r[:product_details][0][:status] == 'SUCCESS'
            bc = BankCard.find(m.dig(:wqf_info, :bank_card_id))
            m.partial_update wqf_info: {
              ent_id: r[:ent_id],
              ent_acct_id: r[:product_details][0][:accounts][0][:ent_acct_id],
              ent_name: m.dig(:corporate, :full_name),
              bank_account_number_last4: bc[:account_num][-4, 4],
            }
          end
          { code: 0, msg: r[:product_details][0][:status] }
        else
          { code: 0, msg: r[:status] }
        end
      else
        Debug.log(title: 'wqf_open_query_err', resp: r)
        { code: 'wqf_open_query_err', msg: [r[:error][:code], r[:error][:desc]].join(',') }
      end
    end

  end
end
