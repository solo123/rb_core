# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module ZxzbUtils
    # TEST_URL = 'https://111.205.207.144:7002/ecp/httpMhtInFwd' 测试环境
    # TEST_URL = 'https://111.205.207.141:7002/ecp/httpMhtInFwd' 版本环境
    # TEST_MCH_NO = '3300001000004834'
    # TEST = 'Alex'

    # JAR = Rjb::load(Dir['cmbc/jars/*.jar'].join(':'), ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])
    # # JAR = Rjb::load(Dir['cmbc/jars/*.jar'].join(':'), ['-Djava.awt.headless=true'])
    # JC = Rjb::import('cfca.util.cipher.lib.JCrypto')
    # JC.getInstance.initialize(JC.JSOFT_LIB, nil)
    # SESSION          = JC.getInstance.openSession(JC.JSOFT_LIB)
    ZXZB_PUBLIC_CERT = File.read(MyEnv[:zxzb_public_cert])
    # SFTP_FILE_DIR    = '/home/sftpuser1/upload/'
    # ECP_FILE_DIR     = '/js/websites/data/ecp_bills/'
    # POOUL2ECP_SFTP   = '/home/sftpuser1/pay_orders/'
    # PAY_ORDERS_DIR   = '/js/websites/data/pooul2ecp_bills/'
    # STR              = Rjb::import('java.lang.String')
    # XC               = Rjb::import('cfca.x509.certificate.X509Cert')
    # Mechanism        = Rjb::import('cfca.sm2rsa.common.Mechanism')
    # EnvelopeUtil     = Rjb::import('cfca.util.EnvelopeUtil')
    # Ku               = Rjb::import('cfca.util.KeyUtil')
    # Su               = Rjb::import('cfca.util.SignatureUtil2')
    # Cu               = Rjb::import('cfca.util.CertUtil')

    module_function
    # 加密
    def encrypt(body)
      # xc_instance = XC.new(CMBC_PUBLIC_CERT)
      # data_bytes = STR.new_with_sig('Ljava.lang.String;', body.to_json).getBytes('UTF8')
      # EnvelopeUtil.envelopeMessage(data_bytes, Mechanism.SM4_CBC, [xc_instance], SESSION)
      doc = { public_cert: ZXZB_PUBLIC_CERT, body: body.to_json }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/encrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 签名
    def sign(body, platform_merchant)
      # sm2_path = STR.new_with_sig('Ljava.lang.String;', platform_merchant.private_key_fn)
      # sm2_bytes = STR.new_with_sig('Ljava.lang.String;', sm2_path).getBytes('UTF8')
      # sm2Pass = STR.new_with_sig('Ljava.lang.String;', platform_merchant.key_pass)
      # custPrivateKey = Ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
      # sign_util = Su.new
      # sign_util.setSm2WithZFlag(true)
      # sign_bytes = STR.new_with_sig('Ljava.lang.String;', body.to_json).getBytes('UTF8')
      # sign_util.p1SignMessage(Mechanism.SM3_SM2, sign_bytes, custPrivateKey, SESSION)
      doc = { merchant_id: platform_merchant._id + '_zxzb', key_pass: platform_merchant.zxzb_key_pass, body: body.to_json }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/sign', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 解密
    def decrypt(body, platform_merchant)
      # fn = platform_merchant.private_key_fn
      # sm2_path = STR.new_with_sig('Ljava.lang.String;', fn)
      # sm2_bytes = STR.new_with_sig('Ljava.lang.String;', sm2_path).getBytes('UTF8')
      # sm2Pass = STR.new_with_sig('Ljava.lang.String;', platform_merchant.key_pass)
      # priKey = Ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
      # cert = Cu.getCertFromSM2(fn)
      # base64Bytes = STR.new_with_sig('Ljava.lang.String;', body).getBytes('UTF8')
      # EnvelopeUtil.openEvelopedMessage(base64Bytes, priKey, cert, SESSION).force_encoding('UTF-8')
      doc = { merchant_id: platform_merchant._id + '_zxzb', key_pass: platform_merchant.zxzb_key_pass, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 验签
    def verify(sgntr, body)
      # plain = STR.new_with_sig('Ljava.lang.String;', body).getBytes('UTF8')
      # sign = STR.new_with_sig('Ljava.lang.String;', sgntr).getBytes('UTF8')
      # sign_util = Su.new
      # sign_util.setSm2WithZFlag(true)
      # sign_util.p1VerifyMessage(Mechanism.SM3_SM2, plain, sign, XC.new(CMBC_PUBLIC_CERT).getPublicKey, SESSION)
      doc = { public_cert: ZXZB_PUBLIC_CERT, sgntr: sgntr, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 文件解密验签
    def decrypt_file(base_name, platform_merchant)
      # doc = {
      #   key_pass: platform_merchant.key_pass,
      #   merchant_id: platform_merchant._id,
      #   # file_path: '/home/sftpuser1/download/',
      #   file_path: '/home/sftpuser1/upload/',
      #   base_name: base_name
      # }
      # HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/decrypt_file', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      en_file_path = STR.new_with_sig('Ljava.lang.String;', SFTP_FILE_DIR + base_name + '.txt')
      sign_file_path = STR.new_with_sig('Ljava.lang.String;', SFTP_FILE_DIR + base_name + '.tmp')
      out_file_path = STR.new_with_sig('Ljava.lang.String;', ECP_FILE_DIR + base_name + '.csv')

      fn = platform_merchant.private_key_fn
      sm2_path = STR.new_with_sig('Ljava.lang.String;', fn)
      sm2_bytes = STR.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
      sm2Pass = STR.new_with_sig('Ljava.lang.String;', platform_merchant.zxzb_key_pass)

      signatureUtil2 = Su.new
      mhtPriKey = Ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
      mhtRcvX509Cert = Cu.getCertFromSM2(sm2_bytes)
      EnvelopeUtil.openEnvelopedFile(en_file_path, sign_file_path, mhtPriKey, mhtRcvX509Cert, SESSION)

      signatureUtil2.p7VerifyFileAttach(sign_file_path, out_file_path, SESSION)
    end

    # 文件加签加密
    def encrypt_file(platform_merchant, base_name, w_date)
      xc_instance = XC.new(ZXZB_PUBLIC_CERT)

      source = PAY_ORDERS_DIR + base_name + '.csv'
      signed = PAY_ORDERS_DIR + base_name + '.tmp'
      dested = POOUL2ECP_SFTP + w_date.strftime('%Y%m%d') + '/' + base_name + '.csv'

      dir = POOUL2ECP_SFTP + w_date.strftime('%Y%m%d')
      Dir.mkdir(dir) unless Dir.exist?(dir)

      # 签名
      sign_util = Su.new
      sign_util.setSm2WithZFlag(true);
      sm2_path = STR.new_with_sig('Ljava.lang.String;', platform_merchant.private_key_fn)
      sm2_bytes = STR.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
      sm2Pass = STR.new_with_sig('Ljava.lang.String;', platform_merchant.zxzb_key_pass)
      custPrivateKey = Ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
      custCert = Cu.getCertFromSM2(platform_merchant.private_key_fn)
      sign_util.p7SignFileAttach(Mechanism.SM3_SM2, source, signed, custPrivateKey, custCert, SESSION)
      
      # 加密
      EnvelopeUtil.envelopeFile(signed, dested, Mechanism.SM4_CBC, [xc_instance], SESSION)
    end

    #-------------

    # 测试签约
    def open_acc(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      data = merchant.zxzb_data.merge({ customerSignId: pm[:zxzb_config][:sign_no], acctNo: pm[:zxzb_config][:ecp_account_number] }).compact
      doc = {
        transCode: 'EIST_T01000401', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str32, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.zxzb_config[:ecp_merchant_num],
        productCode: '', # 需要去要下产品编码
        systemCode: '911', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      puts '开户请求报文'
      puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      puts '开户返回报文'
      puts resp
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          # "cmbc_info" => {
          #   "fundAccName" => "帝王洁具",
          #   "fundAcc" => "9902000008464224"
          # }
          info = JSON.parse(body)
          merchant.set zxzb_info: {
            fundAccName: info['vacctName'],
            fundAcc: info['vacctNo'],
          }
        else
          Debug.log resp.merge(title: 'zxzb open_acc, verify fail')
        end
      else
        Debug.log resp.merge(title: 'zxzb open_acc, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    # 为子账户绑定入金卡
    def bind merchant, bk_id, bind_type, open_type
      now = Time.current
      pm = merchant.platform_merchant
      bk = BankCard.find(bk_id)
      data = {
        customerSignId: pm[:zxzb_config][:sign_no],
        vacctNo: merchant[:zxzb_info][:fundAcc],
        operType: open_type, # 1-新增绑卡；2-修改绑卡；3-解除绑卡
        bindAcctNo: bk[:account_num],
        bindAcctName: bk[:owner_name],
      }
      doc = {
        transCode: 'EIST_T01000410', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.zxzb_config[:ecp_merchant_num],
        productCode: '', # 需要去要下产品编码
        systemCode: '911', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      # puts '绑卡请求报文'
      # puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      # puts '绑卡返回报文'
      # puts resp
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          if open_type.to_s == '3'
            merchant.update('zxzb_info.bank_card_id' => '')
          else
            merchant.update('zxzb_info.bank_card_id' => bk_id)
          end
        else
          Debug.log resp.merge(title: 'zxzb bind, verify fail')
        end
      else
        Debug.log resp.merge(title: 'zxzb bind, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    # 实体账号资金明细查询
    def acct_fund_detail(pm, data)
      now = Time.current
      # data = {
      #   customerSignId: '',
      #   acctNo: '672043601',
      #   dateFrom: '20180710',
      #   dateTo: '20180711',
      #   pageSize: '20',
      #   currentPage: '1'
      # }
      doc = {
        transCode: 'EIST_Q01000302', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.zxzb_config[:ecp_merchant_num],
        productCode: '', # 需要去要下产品编码
        systemCode: '911', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      puts '实账户资金明细查询请求报文'
      puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      puts '实账户资金明细查询返回报文'
      puts resp
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          resp['body']
        else
          Debug.log resp.merge(title: 'zxzb acct_fund_detail, verify fail')
        end
      else
        Debug.log resp.merge(title: 'zxzb acct_fund_detail, respCode not 00000')
      end

      resp
    end

    # 销户
    def close(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      data = {
        vacctNo: merchant.zxzb_info[:fundAcc],
        customerSignId: pm[:zxzb_config][:sign_no]
      }
      doc = {
        transCode: 'EIST_T01000402', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.zxzb_config[:ecp_merchant_num],
        productCode: '', # 需要去要下产品编码
        systemCode: '911', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      puts '销户请求报文'
      puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      puts '销户返回报文'
      puts resp
      if resp['respCode'] == '0000'
        merchant.partial_update zxzb_info: { closed: true }
        merchant.reload
      else
        Debug.log resp.merge(title: 'zxzb close, respCode not 0000')
      end
      { req_doc: doc, resp_doc: resp }
    end

  end
end
