# frozen_string_literal: true

module Ns
  module SnbUtils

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
    def encrypt_key key, platform_merchant
      pub = OpenSSL::PKey::RSA.new(platform_merchant[:snb_config][:public_key])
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
    def sign doc, platform_merchant
      pkey = OpenSSL::PKey::RSA.new(platform_merchant[:snb_config][:private_key])
      signature = pkey.sign(OpenSSL::Digest::SHA256.new, to_snb_signing_str(doc))
      hex_signature = signature.unpack('H*').first
    end

    # 解密key
    def decrypt_key str, platform_merchant
      s = [str].pack("H*")
      pkey = OpenSSL::PKey::RSA.new(platform_merchant[:snb_config][:private_key])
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
    def verify doc, signature, platform_merchant
      pkey = OpenSSL::PKey::RSA.new(platform_merchant[:snb_config][:public_key])
      result = pkey.verify(OpenSSL::Digest::SHA256.new, [signature].pack('H*'), to_snb_signing_str(doc))
    end

    # 通用请求
    def req transCode, payload, platform_merchant, channel_serial_no = nil
      url = platform_merchant[:snb_config][:url] + transCode
      secret_key = SecureRandom.hex(20)
      now = Time.current
      channel_serial_no = platform_merchant[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5) if channel_serial_no.blank?
      doc = {
        appCode: platform_merchant[:snb_config][:app_code],
        channelSerialNo: channel_serial_no,
        timestamp: now.strftime('%F %T'),
        algorithm: 'SHA256withRSA',
        channelId: platform_merchant[:snb_config][:channel_no],
        secretKey: encrypt_key(secret_key, platform_merchant),
        transCode: transCode,
        terminal: '5',
        ipAddress: '119.23.228.201',
      }
      sign_doc = payload.merge(doc)
      doc[:signature] = sign(sign_doc, platform_merchant)
      doc[:payload] = encrypt(payload, secret_key)
      puts '苏宁平台资金管家' + transCode + '请求报文：'
      puts doc + payload
      headers = {
        'charset' => 'UTF-8',
        'Content-Type' => 'application/x-www-form-urlencoded',
        'version' => '1.0',
        'appCode' => platform_merchant[:snb_config][:app_code],
      }
      response = HTTParty.post(url, body: doc, headers: headers, verify: true, timeout: 40, p12: File.read(P12_FILE % platform_merchant.id), p12_password: platform_merchant.snb_config[:p12_pwd])
      resp = JSON.parse(response.body).deep_symbolize_keys
      if resp[:respCode] == '00000000'
        # 正常则进行解密验证操作
        secret_key = decrypt_key(resp[:secretKey], platform_merchant)
        payload = decrypt(resp[:payload], secret_key)
        puts '苏宁平台资金管家' + transCode + '响应报文：'
        puts payload
        payload = JSON.parse(payload).deep_symbolize_keys
        if verify(resp.except(:payload).merge(payload), resp[:signature], platform_merchant)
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

    # {"merUserId":"801730000099011","bankName":"江苏苏宁银行股份有限公司","acctName":"张倩","acctDate":"20210906","acctNbr":"999980173000002301017"}
    # 个人绑卡开户
    def personal_open_acc merchant, bc
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.account.personal.open'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        customerName: merchant.dig(:owner, :name), # 客户名称
        idType: '10', # 证件类型，固定身份证
        idNo: merchant.dig(:owner, :idcard_num), # 证件号码
        phone: merchant.dig(:owner, :mobile), # 手机号
        relCardNbr: bc[:account_num], # 银⾏卡号
        relCardName: bc[:owner_name], # 银⾏账户名
        relCardBankNo: bc[:snb_bank_code], # 开户行行号
        relCardBankName: bc[:bank_name], # 开户行行名
        isBearing: '2', # 是否计息，不计息
        idUrlFront: '/snb_images/images/' + merchant.dig(:owner, :idcard_front_img), # 身份证正面url
        idUrlBack: '/snb_images/images/' + merchant.dig(:owner, :idcard_back_img), # 身份证反面url
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 更新snb_info
        merchant.partial_update snb_info: result[:payload].merge(bank_card_id: bc.id)
        merchant.reload
        # 生成通知
        if merchant.dig(:snb_info, :notify_url).present?
          udoc = merchant.as_json + { bank_card_info: bc.as_json }
          t = {
            url:             merchant.dig(:snb_info, :notify_url),
            jwt_str:         udoc.to_pooul_jwt,
            merchant_id:     merchant.id,
            jwt_content:     udoc
          }
          k = 'snb_open_cb'
          NotifyJob.Constget(k).push!(t)
        end
      end
      result
    end

    # 企业开户，同步返回处理中，有打款验证
    def corporate_open_acc merchant, bc
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.account.enterprise.open'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        acctName: merchant.dig(:business, :short_name), # 账户名称
        corpType: merchant[:license_type].to_s, # 1 公司，2 个体
        isBearing: '2', # 是否计息，不计息
        corpName: merchant.dig(:corporate, :full_name), # 企业名称
        corpIdKind: '2', # 证件类别，1 三证三号，2 三证合一，3 个体工商户
        idType: '22', # 证件类型，22 营业执照
        businessLicenceNo: merchant.dig(:corporate, :license_num), # 三证合⼀时传统⼀社会信⽤代码
        corpContractPhone: merchant.dig(:operator, :mobile), # 企业联系电话
        legalPersonName: merchant.dig(:owner, :name), # 法人姓名
        legalPersonIdNo: merchant.dig(:owner, :idcard_num), # 法人身份证号
        operatorName: merchant.dig(:operator, :name), # 经办人姓名
        operatorIdNo: merchant.dig(:operator, :idcard_num), # 经办人身份证号
        operatorPhone: merchant.dig(:operator, :mobile), # 经办人手机号
        relCardNbr: bc[:account_num], # 银⾏卡号
        relCardName: bc[:owner_name], # 银⾏账户名
        relCardBankNo: bc[:snb_bank_code], # 开户⾏⾏号
        relCardBankName: bc[:bank_name], # 开户⾏⾏名
        openLicCmii: '0', # 开户许可证核准号或基本存款账户编号，预留字段，固定送0
        busiLicenceUrl: '/snb_images/images/' + merchant.dig(:corporate, :license_img), # 营业执照副本 url
        legalPersonIdUrlFront: '/snb_images/images/' + merchant.dig(:owner, :idcard_front_img), # 法⼈个⼈信息⻚ url
        legalPersonIdUrlBack: '/snb_images/images/' + merchant.dig(:owner, :idcard_back_img), # 法⼈国徽⻚ url
        operatorIdUrlFront: '/snb_images/images/' + merchant.dig(:operator, :idcard_front_img), # 经办⼈个⼈信息⻚ url
        operatorIdUrlBack: '/snb_images/images/' + merchant.dig(:operator, :idcard_back_img), # 经办⼈国徽⻚ url
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 更新channelSerialNo
        merchant.partial_update snb_info: {
          bank_card_id: bc.id,
          channelSerialNo: result[:body][:channelSerialNo],
          reqDate: nil,
          # open_count: merchant[:snb_info][:open_count].to_i + 1, # 这里不做并发处理，不考虑一个商户资料同时提交两次开户
          # reqDate: Time.current.strftime('%Y%m%d'),
        }
      end
      result
    end

    # 查询开户结果
    def open_query merchant
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.account.open.query'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        orgChannelSerialNo: merchant[:snb_info][:channelSerialNo], # 原请求流⽔
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 更新orgStatus
        merchant.partial_update snb_info: {
          orgStatus: result[:payload][:orgStatus],
        }
      end
      result
    end

    # 打款金额验证
    def pay_check merchant, fee
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.pay.check'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        orgReqDate: merchant[:snb_info][:reqDate], # 原交易日期
        orgChannelSerialNo: merchant[:snb_info][:channelSerialNo], # 原请求流⽔
        amount: fee.to_yuan, # 打款金额
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 验证成功，立即查询子账簿号
        transCode2 = 'snb.steward.account.open.query'
        payload2 = {
          merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
          orgChannelSerialNo: merchant[:snb_info][:channelSerialNo], # 原请求流⽔
        }.compact_blank
        result2 = req(transCode2, payload2, platform_merchant)
        if result2[:ret]
          if result2[:payload][:orgStatus] == '00'
            # 更新snb_info
            info = result2[:payload].slice(:merUserId, :acctNbr, :acctName, :acctDate, :bankName)
            info[:bank_card_id] = merchant.dig(:snb_info, :verify_bank_card_id) if merchant.dig(:snb_info, :verify_bank_card_id).present?
            merchant.partial_update snb_info: info
            merchant.reload
            # 生成通知
            if merchant.dig(:snb_info, :notify_url).present?
              udoc = merchant.as_json + { bank_card_info: BankCard.find(merchant.dig(:snb_info, :bank_card_id)).as_json }
              t = {
                url:             merchant.dig(:snb_info, :notify_url),
                jwt_str:         udoc.to_pooul_jwt,
                merchant_id:     merchant.id,
                jwt_content:     udoc
              }
              k = 'snb_open_cb'
              NotifyJob.Constget(k).push!(t)
            end
            result2
          else
            { ret: false, errmsg: '开户状态异常，' + result2[:payload][:orgStatus] }
          end
        else
          result2
        end
      else
        result
      end
    end

    # 个人账户变更绑定卡
    def personal_change_bc merchant, bc
      org_bc = BankCard.find(merchant.dig(:snb_info, :bank_card_id))
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.personal.update'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        merUserId: merchant[:snb_info][:merUserId], # 会员号
        acctNbr: merchant[:snb_info][:acctNbr], # 子账号
        orgCardNbr: org_bc[:account_num], # 原银行卡号
        relCardNbr: bc[:account_num], # 银⾏卡号
        relCardName: bc[:owner_name], # 银⾏账户名
        relCardBankNo: bc[:snb_bank_code], # 开户⾏⾏号
        relCardBankName: bc[:bank_name], # 开户⾏⾏名
        relCardPhone: bc[:contact_mobile], # 绑定卡手机号
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 更新closed
        merchant.partial_update snb_info: {
          bank_card_id: bc.id,
        }
      end
      result
    end

    # 企业账户变更绑定卡
    def corporate_change_bc merchant, bc
      org_bc = BankCard.find(merchant.dig(:snb_info, :bank_card_id))
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.enterprise.update'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        merUserId: merchant[:snb_info][:merUserId], # 会员号
        acctNbr: merchant[:snb_info][:acctNbr], # 子账号
        orgCardNbr: org_bc[:account_num], # 原银行卡号
        relCardNbr: bc[:account_num], # 银⾏卡号
        relCardName: bc[:owner_name], # 银⾏账户名
        relCardBankNo: bc[:snb_bank_code], # 开户⾏⾏号
        relCardBankName: bc[:bank_name], # 开户⾏⾏名
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        if result[:payload][:transStatus].to_s != '01'
          # 更新closed
          merchant.partial_update snb_info: {
            verify_bank_card_id: bc.id,
            channelSerialNo: result[:body][:channelSerialNo],
            reqDate: nil,
          }
        end
      end
      result
    end

    # 账户销户
    def close merchant
      platform_merchant = merchant.platform_merchant
      transCode = 'snb.steward.account.cancel'
      payload = {
        merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
        platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
        merUserId: merchant[:snb_info][:merUserId], # 会员号
        acctNbr: merchant[:snb_info][:acctNbr], # 子账号
      }.compact_blank
      result = req(transCode, payload, platform_merchant)
      if result[:ret]
        # 更新closed
        merchant.partial_update snb_info: {
          closed: true,
        }
      end
      result
    end

  end
end
