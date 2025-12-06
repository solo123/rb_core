# 不能加 frozen_string_literal: true

module Ns
  class WithdrawRoute
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:WithdrawRoute) }

    field :withdraw_type, type: Integer # 付款渠道代码,1. 民生银企直连，2. 易票联（云卓），3. 中投，15. 中投代付，22. 中投分账代付，40. 苏宁
    field :sub_mch_id, type: String # 付款渠道对应的商户ID
    field :channel_key, type: String # 付款渠道的秘钥
    # field :channel_key_no, type: String # 付款渠道的秘钥序列号
    field :is_percent, type: Boolean # 手续费方式 是否按百分比，否则就是固定金额
    field :withdraw_fee, type: Integer # 手续费比例或者固定金额

    belongs_to :merchant
    has_many :withdraws

    index merchant_id: 1, withdraw_type: 1, disabled_at: 1

    KEY_TEMPL ={
      public: "-----BEGIN PUBLIC KEY-----\n%s\n-----END PUBLIC KEY-----",
      private: "-----BEGIN RSA PRIVATE KEY-----\n%s\n-----END RSA PRIVATE KEY-----"
    }

    YZ_PUBLIC_KEY = OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAptTghT1nY9twX4VKrvJi
      gGB/klcsP8tH+9aV5TofKskh8PQg8neTSprPMmEsidFGMJ26a4x/E88nJ6wMHAZq
      eWP0x64/GLtIff8r+WZjqBYP9WNiW71NcAsoJEBrlLlLrc5W/9mC+3z0oWYiz+LB
      9E+uMeCV3ocHP42Z6oGeCV6jSe1Sx2UBsCEROYh1nTnZQ13pHIghqO1Fc5MZTcTW
      5k3zviuFL7IJYUW79AIzh9SttcMbUZqGWkf808Ux3BhZzgUTL0g76fpCRjPilmlC
      J/NdyGJ48E0IfMXHeTq3uiEjnO2nzsEV4zvhNoii0F2iH+fgMXBDwGd9O3mLv23g
      IQIDAQAB
      -----END PUBLIC KEY-----
    rsa_key

    YZ_MAX_ENCRYPT_LENGTH = 245 # 云卓的RSA最大加密明文大小
    YZ_MAX_DECRYPT_LENGTH = 256 # 云卓的RSA最大解密密文大小

    def sign data
      case withdraw_type
      when 2 # 云卓
        digest = OpenSSL::Digest::SHA256.new
        s = channel_key.chars.each_slice(64).map { |e| e.join }.join "\n"
        rsa_key_str = format(KEY_TEMPL[:private], s)
        pri = OpenSSL::PKey::RSA.new rsa_key_str
        Base64.strict_encode64(pri.sign(digest, data))
      when 3 # 中投分账
        mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
        str = data.to_json
        doc = {
          str: str,
          id: mc[:zt_platmerid].present? ? mc[:merchant_id] : 'pooul_ztfz.pfx',
          pwd: mc[:zt_platmerid].present? ? mc[:zt_platpwd] : 'Gogo0529'
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/sign', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 15 # 中投代付
        str = data.to_multi_xml(false)
        doc = {
          str: str,
          id: 'wr_' + id.to_s,
          pwd: self[:channel_key]
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/sign', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 22 # 中投分账代付
        mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
        str = data.to_json
        doc = {
          str: str,
          id: mc[:zt_platmerid].present? ? mc[:merchant_id] : 'pooul_ztfz.pfx',
          pwd: mc[:zt_platmerid].present? ? mc[:zt_platpwd] : 'Gogo0529'
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/sign', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      else
      end
    end

    def encrypt data
      case withdraw_type
      when 2 # 云卓
        bytes_array = data.unpack("C*")
        input_length = bytes_array.length

        encryt_str, offset, i = "", 0, 0
        begin
          encryt_bytes = bytes_array[offset, YZ_MAX_ENCRYPT_LENGTH]
          encryt_str << YZ_PUBLIC_KEY.public_encrypt(encryt_bytes.pack("C*")) # 加密
          offset = (i += 1) * YZ_MAX_ENCRYPT_LENGTH
        end while input_length - offset > 0

        Base64::strict_encode64(encryt_str)
      when 3 # 中投分账
        doc = {
          str: data.to_json
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/encrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 15 # 中投代付
        doc = {
          str: data.to_multi_xml
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/encrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 22 # 中投分账代付
        doc = {
          str: data.to_json
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/encrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      else
      end
    end

    def decrypt data
      case withdraw_type
      when 2 # 云卓
      when 3 # 中投分账
        mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
        doc = {
          str: data,
          id: mc[:zt_platmerid].present? ? mc[:merchant_id] : 'pooul_ztfz.pfx',
          pwd: mc[:zt_platmerid].present? ? mc[:zt_platpwd] : 'Gogo0529'
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/decrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 15 # 中投代付
        doc = {
          str: data,
          id: 'wr_' + id.to_s,
          pwd: self[:channel_key]
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/decrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 22 # 中投分账代付
        mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
        doc = {
          str: data,
          id: mc[:zt_platmerid].present? ? mc[:merchant_id] : 'pooul_ztfz.pfx',
          pwd: mc[:zt_platmerid].present? ? mc[:zt_platpwd] : 'Gogo0529'
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/decrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      else
      end
    end

    def verify data, signature
      case withdraw_type
      when 2 # 云卓
        digest = OpenSSL::Digest::SHA256.new
        YZ_PUBLIC_KEY.verify(digest, Base64.strict_decode64(signature), data)
      when 3 # 中投分账
        str = data.to_json unless data.is_a? String
        doc = {
          str: str,
          sign: signature
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/verify', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 15 # 中投代付
        str = data.to_multi_xml(false)
        doc = {
          str: str,
          sign: signature
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/verify', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      when 22 # 中投分账代付
        str = data.to_json unless data.is_a? String
        doc = {
          str: str,
          sign: signature
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/verify', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      else
      end
    end

    # 查询上游余额
    def balance
      case withdraw_type
      when 2 # 云卓
        yz_balance
      when 3
        ztfz_balance
      when 15
        ztdf_balance
      when 22
        ztfzdf_balance
      when 40
        snb_balance
      else
      end
    end

    # 云卓查询上游余额
    def yz_balance
      url = 'https://efps.epaylinks.cn/api/acc/accountQuery'
      data = {
        customerCode: sub_mch_id,
        accountType: '2',
        nonceStr: nonce_str
      }
      headers = {
        'x-efps-sign-no' => channel_key_no, # 签名证书的序列号
        'x-efps-sign-type' => 'SHA256withRSA',
        'x-efps-sign' => sign(data.to_json), # 签名值
        'x-efps-timestamp' => Time.current.strftime('%Y%m%d%H%M%S')
      }
      response = HTTParty.post(url, body: data.to_json, headers: { 'content-type' => 'application/json' }.merge(headers))
      signature = response.headers['x-efps-sign']
      if verify(response.body, signature)
        Json(response.body)
      else
        Debug.log(title: 'yz_query_balance_verify_err', body: response.body, sign: signature)
        app_raise :yz_query_balance_verify_err
      end
    end

    # 中投分账查询上游余额
    def ztfz_balance
      url = 'https://www.umbpay.cn/cashier/trans/service.do'
      platmerid = PayRoute::Ztfz::PLATMERID
      mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
      platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
      head = {
        platmerid: platmerid,
        tranflow: platmerid + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CAS011',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: sub_mch_id,
      }
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: sign(d) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = decrypt(response.body)
      r = Json(resp)
      if verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
        r[:message][:data][:body]
      else
        Debug.log(title: 'ztfz_query_balance_verify_err', body: r)
        app_raise :ztfz_query_balance_verify_err
      end
    end

    # 中投代付查询上游余额
    def ztdf_balance
      url = 'https://www.umbpay.cn:9380/agentCollPayPlatPre/msgProcess/acceptXmlReq.do'
      head = {
        version: '2.0.0',
        msgtype: '0001',
        channelno: '99',
        merchantno: self[:sub_mch_id],
        trandate: Time.current.strftime('%Y%m%d'),
        trantime: Time.current.strftime('%H%M%S'),
        bussflowno: self[:sub_mch_id] + SecureRandom.hex(8),
        trancode: 'CP0020',
      }
      body = {
        acctNo: self[:virtual_account],
      }
      d = { data: { body: body, head: head } }
      data = { message: { data: { body: body, head: head }, sign: sign(d) } }
      doc = {
        mac: '',
        xml: encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = decrypt(response.body.to_s[4..-1])
      r = Hash.from_simple_xml(resp)
      if verify({ data: r[:message][:data] }, r[:message][:sign])
        r[:message][:data][:body]
      else
        Debug.log(title: 'ztdf_query_balance_verify_err', body: r)
        app_raise :ztdf_query_balance_verify_err
      end
    end

    # 中投分账代付查询上游余额
    def ztfzdf_balance
      url = 'https://www.umbpay.cn/cashier/trans/service.do'
      platmerid = PayRoute::Ztfz::PLATMERID
      mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
      platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
      head = {
        platmerid: platmerid,
        tranflow: platmerid + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CAS011',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: sub_mch_id,
      }
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: sign(d) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = decrypt(response.body)
      r = Json(resp)
      if verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
        r[:message][:data][:body]
      else
        Debug.log(title: 'ztfzdf_query_balance_verify_err', body: r)
        app_raise :ztfzdf_query_balance_verify_err
      end
    end

    # 苏宁查询上游余额
    def snb_balance
      pm = merchant.platform_merchant
      transCode = 'snb.steward.account.balance.query'
      payload = {
        merchantId: pm[:snb_config][:merchant_no], # 商户编号
        platformcd: pm[:snb_config][:platform_no], # 平台编号
        list: [
          {
            merUserId: merchant.dig(:snb_info, :merUserId), # 会员号
            acctNbr: merchant.dig(:snb_info, :acctNbr), # 子账号
          },
        ],
      }.compact_blank
      result = SnbUtils.req(transCode, payload, pm)
      if result[:ret]
        result[:payload][:list][0]
      else
        Debug.log(title: 'snb_query_balance_verify_err', withdraw_route: id, result: result)
        app_raise :snb_query_balance_verify_err
      end
    end

  end
end
