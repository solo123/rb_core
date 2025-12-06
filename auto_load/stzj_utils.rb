# frozen_string_literal: true

module Ns
  module StzjUtils

    PUBLIC_KEY = File.read(MyEnv[:stzj_public_key])
    PRIVATE_KEY = File.read(MyEnv[:stzj_private_key])
    SSL_P12_FILE = File.read(MyEnv[:stzj_ssl_p12])
    SSL_P12_PWD = MyEnv[:stzj_ssl_p12_pwd]
    REQ_URL = MyEnv[:stzj_req_url]

    module_function

    # 苏宁的签名格式
    def to_snb_signing_str doc
      if doc.is_a?(Hash)
        except_keys = [:sign, :signature]
        str = doc.except(*except_keys).stringify_keys.to_a.sort.map{ |arr| arr.map{ |s| (s.is_a?(String) ? CGI.escape(s) : CGI.escape(to_snb_signing_str(s))) }.join('=') }.join('&')
      else
        str = doc.map{ |s| s.is_a?(String) ? s : to_snb_signing_str(s) }.join
      end
    end

    # 加密key
    def encrypt_key key
      pub = OpenSSL::PKey::RSA.new(PUBLIC_KEY)
      result = pub.public_encrypt(key).unpack("H*").first
    end

    # 加密报文
    def encrypt payload, random
      doc = {
        str: payload.to_json,
        random: random,
      }
      response = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/snb/encrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
    end

    # 签名
    def sign doc
      pkey = OpenSSL::PKey::RSA.new(PRIVATE_KEY)
      signature = pkey.sign(OpenSSL::Digest::SHA256.new, to_snb_signing_str(doc))
      hex_signature = signature.unpack('H*').first
    end

    # 解密key
    def decrypt_key str
      s = [str].pack("H*")
      pkey = OpenSSL::PKey::RSA.new(PRIVATE_KEY)
      result = pkey.private_decrypt(s, OpenSSL::PKey::RSA::PKCS1_PADDING)
    end

    # 解密报文
    def decrypt str, random
      doc = {
        str: str,
        random: random,
      }
      response = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/snb/decrypt', body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
    end

    # 验签
    def verify doc, signature
      pkey = OpenSSL::PKey::RSA.new(PUBLIC_KEY)
      result = pkey.verify(OpenSSL::Digest::SHA256.new, [signature].pack('H*'), to_snb_signing_str(doc))
    end

    # 通用请求
    def req transCode, payload, platform_merchant, channel_serial_no = nil
      url = REQ_URL + transCode
      secret_key = SecureRandom.hex(20)
      now = Time.current
      channel_serial_no = platform_merchant[:stzj_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5) if channel_serial_no.blank?
      doc = {
        appCode: platform_merchant[:stzj_config][:app_code],
        channelSerialNo: channel_serial_no,
        timestamp: now.strftime('%F %T'),
        algorithm: 'SHA256withRSA',
        channelId: platform_merchant[:stzj_config][:channel_no],
        secretKey: encrypt_key(secret_key),
        transCode: transCode,
        terminal: '5',
        ipAddress: '119.23.228.201',
      }
      sign_doc = payload.merge(doc)
      doc[:signature] = sign(sign_doc)
      doc[:payload] = encrypt(payload, secret_key)
      puts '苏宁生态资金管家' + transCode + '请求报文：'
      puts doc + payload
      headers = {
        'charset' => 'UTF-8',
        'Content-Type' => 'application/x-www-form-urlencoded',
        'version' => '1.0',
        'appCode' => platform_merchant[:stzj_config][:app_code],
      }
      response = HTTParty.post(url, body: doc, headers: headers, verify: true, timeout: 40, p12: SSL_P12_FILE, p12_password: SSL_P12_PWD)
      resp = JSON.parse(response.body).deep_symbolize_keys
      if resp[:respCode] == '00000000'
        # 正常则进行解密验证操作
        secret_key = decrypt_key(resp[:secretKey])
        payload = decrypt(resp[:payload], secret_key)
        puts '苏宁生态资金管家' + transCode + '响应报文：'
        puts payload
        payload = JSON.parse(payload).deep_symbolize_keys
        if verify(resp.except(:payload).merge(payload), resp[:signature])
          # 正常响应
          { ret: true, payload: payload, body: resp.slice(:channelSerialNo, :serialNo) }
        else
          # 验签不通过
          Debug.log resp.merge(title: transCode + ' verify fail')
          { ret: false, errmsg: '返回值验签不通过' }
        end
      else
        Debug.log resp.merge(title: transCode + ' respCode not 00000000')
        return { ret: false, errmsg: [resp[:respCode], resp[:respMsg]].compact_blank.join(',') }
      end
    end

    # {"merUserId":"801810000124826","acctName":"生态资管测试","acctDate":"20211006","acctNbr":"999980181000000407822"}
    # 子账簿开户
    def open_acc merchant
      platform_merchant = merchant.platform_merchant
      if merchant.license_type == 3
        transCode = 'snb.steward.personal.subbook.open'
        payload = {
          merchantId: platform_merchant[:stzj_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:stzj_config][:platform_no], # 平台编号
          merUserName: merchant.dig(:owner, :name) || merchant.dig(:business, :short_name), # 会员名称
          # idNo: merchant.dig(:owner, :idcard_num), # 身份证号，输入后会做联网核查，通过后不可变更
          # # acctName: '', # 账户名称，不传，默认用平台的
          # # phone: '', # 手机号
          # # remark: '', # 备注
        }.compact_blank
      else
        transCode = 'snb.steward.enterprise.subbook.open'
        payload = {
          merchantId: platform_merchant[:stzj_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:stzj_config][:platform_no], # 平台编号
          corpType: merchant.license_type.to_s, # 1 公司，2 个体
          corpName: merchant.dig(:corporate, :full_name), # 企业名称
          # # acctName: '佛山市泓池贸易', # 账户名称，不传，默认用平台的
          # businessLicenceNo: merchant.dig(:corporate, :license_num), # 三证合⼀时传统⼀社会信⽤代码，绑卡开户三项必输
          # legalPersonName: merchant.dig(:owner, :name), # 法人姓名
          # legalPersonIdNo: merchant.dig(:owner, :idcard_num), # 法人身份证号
          # # operatorName: '周黎明', # 经办人姓名
          # # operatorIdNo: '320101199012120198', # 经办人身份证号
          # # operatorPhone: '13728806667', # 经办人手机号
          # # remark: '', # 备注
        }.compact_blank
      end
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 更新stzj_info
        merchant.partial_update stzj_info: result[:payload]
      end
      result
    end

  end
end
