# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module CmbcUtils
    # TEST_URL = 'https://111.205.207.144:7002/ecp/httpMhtInFwd' 测试环境
    # TEST_URL = 'https://111.205.207.141:7002/ecp/httpMhtInFwd' 版本环境
    # TEST_MCH_NO = '3300001000004834'
    # TEST = 'Alex'

    JAR = Rjb::load(Dir['cmbc/jars/*.jar'].join(':'), ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])
    # JAR = Rjb::load(Dir['cmbc/jars/*.jar'].join(':'), ['-Djava.awt.headless=true'])
    JC = Rjb::import('cfca.util.cipher.lib.JCrypto')
    JC.getInstance.initialize(JC.JSOFT_LIB, nil)
    SESSION          = JC.getInstance.openSession(JC.JSOFT_LIB)
    CMBC_PUBLIC_CERT = File.read(MyEnv[:cmbc_public_cert])
    SFTP_FILE_DIR    = '/home/sftpuser1/upload/'
    ECP_FILE_DIR     = '/js/websites/data/ecp_bills/'
    POOUL2ECP_SFTP   = '/home/sftpuser1/pay_orders/'
    PAY_ORDERS_DIR   = '/js/websites/data/pooul2ecp_bills/'
    STR              = Rjb::import('java.lang.String')
    XC               = Rjb::import('cfca.x509.certificate.X509Cert')
    Mechanism        = Rjb::import('cfca.sm2rsa.common.Mechanism')
    EnvelopeUtil     = Rjb::import('cfca.util.EnvelopeUtil')
    Ku               = Rjb::import('cfca.util.KeyUtil')
    Su               = Rjb::import('cfca.util.SignatureUtil2')
    Cu               = Rjb::import('cfca.util.CertUtil')

    module_function
    # 加密
    def encrypt(body)
      # xc_instance = XC.new(CMBC_PUBLIC_CERT)
      # data_bytes = STR.new_with_sig('Ljava.lang.String;', body.to_json).getBytes('UTF8')
      # EnvelopeUtil.envelopeMessage(data_bytes, Mechanism.SM4_CBC, [xc_instance], SESSION)
      doc = { public_cert: CMBC_PUBLIC_CERT, body: body.to_json }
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
      doc = { merchant_id: platform_merchant._id, key_pass: platform_merchant.key_pass, body: body.to_json }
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
      doc = { merchant_id: platform_merchant._id, key_pass: platform_merchant.key_pass, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 验签
    def verify(sgntr, body)
      # plain = STR.new_with_sig('Ljava.lang.String;', body).getBytes('UTF8')
      # sign = STR.new_with_sig('Ljava.lang.String;', sgntr).getBytes('UTF8')
      # sign_util = Su.new
      # sign_util.setSm2WithZFlag(true)
      # sign_util.p1VerifyMessage(Mechanism.SM3_SM2, plain, sign, XC.new(CMBC_PUBLIC_CERT).getPublicKey, SESSION)
      doc = { public_cert: CMBC_PUBLIC_CERT, sgntr: sgntr, body: body }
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
      sm2Pass = STR.new_with_sig('Ljava.lang.String;', platform_merchant.key_pass)

      signatureUtil2 = Su.new
      mhtPriKey = Ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
      mhtRcvX509Cert = Cu.getCertFromSM2(sm2_bytes)
      EnvelopeUtil.openEnvelopedFile(en_file_path, sign_file_path, mhtPriKey, mhtRcvX509Cert, SESSION)

      signatureUtil2.p7VerifyFileAttach(sign_file_path, out_file_path, SESSION)
    end

    # 文件加签加密
    def encrypt_file(platform_merchant, base_name, w_date)
      xc_instance = XC.new(CMBC_PUBLIC_CERT)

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
      sm2Pass = STR.new_with_sig('Ljava.lang.String;', platform_merchant.key_pass)
      custPrivateKey = Ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
      custCert = Cu.getCertFromSM2(platform_merchant.private_key_fn)
      sign_util.p7SignFileAttach(Mechanism.SM3_SM2, source, signed, custPrivateKey, custCert, SESSION)
      
      # 加密
      EnvelopeUtil.envelopeFile(signed, dested, Mechanism.SM4_CBC, [xc_instance], SESSION)
    end

    #-------------
    #
    # 测试签约

    # 测试签约
    def test001(merchant)
      now = Time.current
      # data ||= {
      #   clientType: '0',
      #   clientId: '000019',
      #   clientName: '张三',
      #   idType: '0',
      #   idCode: '100000199808039192',
      #   actorName: '张三',
      #   actorIdCode: '100000299808039192',
      #   mobile: '13728806667',
      #   bankAcc: '6217909989093781098',
      #   bankNo: '',
      #   openBranchNo: ''
      # }
      #
      pm = merchant.platform_merchant
      data = merchant.cmbc_data.merge({ signNo: pm[:cmbc_config][:sign_no] }).compact
      doc = {
        transCode: 'SCS_T000006', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str32, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      # response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      if pm[:cmbc_config][:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          # "cmbc_info" => {
          #   "fundAccName" => "帝王洁具",
          #   "fundAcc" => "9902000008464224"
          # }
          merchant.set cmbc_info: JSON.parse(body)
        else
          Debug.log resp.merge(title: 'test001, verify fail')
        end
      else
        Debug.log resp.merge(title: 'test001, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    # 生成账单收款账号
    def generate_co_acc(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      data = merchant.cmbc_data.merge(clientId: merchant.id + '-co').merge({ signNo: pm[:cmbc_config][:sign_no] }).compact
      doc = {
        transCode: 'SCS_T000006', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str32, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      # response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      if pm[:cmbc_config][:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          # "cmbc_info" => {
          #   "fundAccName" => "帝王洁具",
          #   "fundAcc" => "9902000008464224"
          # }
          merchant.set cmbc_co_info: JSON.parse(body).merge(ecp_bank_branch: pm.dig(:cmbc_config, :ecp_bank_branch))
        else
          Debug.log resp.merge(title: 'generate_co_acc, verify fail')
        end
      else
        Debug.log resp.merge(title: 'generate_co_acc, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    # 测试余额变动通知
    def test002
      @t = {
        'body'=>'MIICyAYKKoEcz1UGAQQCA6CCArgwggK0AgECMYGdMIGaAgECgBQ0Kx7KpTN0MmPCPw6aJ0eJ4A8cyTANBgkqgRzPVQGCLQMFAARwBiGwM3yqF/1mdvS9nwQVHHDT36qKkWTuCK1a6e0UgTG4t3eHXC6stoPQaqiTj8bfA/xeRM4E1YBm7xwkTtcot+NmlLd3KBeCPkNl4OdTdfnAniDVisTvuH25ehv5vPABd6uzOhqFurSaJLs2Kv/gsTCCAg0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQogr2j9k0g9uFCtwWj+ywzICCAeCeNp+3SeILcXJpdoY7dh/JAS7SJkX7tM+ZHuvIr0tciE7MviIvkha/rExEEccdLdE52ySkX5l+POfcBgHzeS2ZdN/wYYeB8RvcCHc3docpUX9Vw90sPa5KYcSmqZQaHbP+Od1P47gqImYKJCS5pljsjKDLdRRBRftP5V3LHWN/m92h3Vz/QCPmMoS+F2/Sb/LkNXwHXhELw3V5IXnMB8EFov1u+gml2WvX5OEqO4WNozAE/wJnjtP/sHVwT+z+ipEysXYBqovfkQKe8WV11pYCqIn9gP2fpVyoxTP527Sdtfloojet49uiREd0IlAQ46e1w27jmATCmb0vDNJyV2uMy3yw2WDwjoe32DeGHbMz47jzdQsnGpxCmtck/WvTFwEfTa4EpZmqGteGrDQf2GuagEPw1j9D+EHb53AEgr+ODBuKhL3Lg5Ceac7Wrw52lXtnwjTq2HMuORcuK2uPTyCpx7zRVk3/ol1IQJ2pWChyfdPuhznlNBJylv1iODm/e3MeDK+PAMEGOtbR+G9sBOoYEsqqqS9ELA8tWDzteqDOcLkNxzVlG1+mv/yi9fk7QgHnkLuasPI/m4bVaDVaHxEpjbyhcJYcNrT23gcuy0MxF5Yu1Kh2qKqt8PfgzOSyGgA=',
        'sgntr'=>'MEUCIQCiVFn/gcxD5gPe1ZMxHtpanHgcne0P4WmMH1vpqse1WQIgaFeZKVIcUGZd28omQZQZQwvuY5Ln92cFTGlKH7xrJRY=',
        # 'channelType'=>nil,
        # 'remark'=>nil,
        # 'systemCode'=>'G08',
        # 'reqSeq'=>'31000201807110031096213544C63444',
        # 'charset'=>'utf-8',
        # 'operNo'=>nil,
        # 'reserve2'=>nil,
        # 'version'=>'02',
        # 'transDate'=>'20180711',
        # 'transType'=>'000000'
        # 'source'=>nil,
        # 'securityType'=>nil,
        # 'reqTime'=>'20180711101437336',
        # 'transTime'=>'101437336',
        # 'channelNumber'=>nil,
        # 'reserve'=>nil,
        # 'branchNo'=>nil,
        # 'merchantNum'=>'3300001000004834',
        # 'transCode'=>'SCS_N000001'
      }
      body = decrypt(@t['body'])
      puts body
      puts verify(@t['sgntr'], body)
    end

    # 为子账户绑定入金卡
    def bind merchant, bk_id, bind_type
      now = Time.current
      pm = merchant.platform_merchant
      bk = BankCard.find(bk_id)
      data = {
        signNo: pm[:cmbc_config][:sign_no],
        clientId: (bind_type.to_s == '1' ? merchant.id : (merchant.id + '-co')),
        bankAcc: bk[:account_num],
        bankAccName: bk[:owner_name],
      }
      doc = {
        transCode: 'SCS_T000009', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      puts '绑卡请求报文'
      puts doc + { decrypt_data: data }
      if pm[:cmbc_config][:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)
      puts '绑卡返回报文'
      puts resp
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        puts '绑卡返回body'
        puts body
        if verify(resp['sgntr'], body)
          if bind_type.to_s == '1'
            merchant.update('cmbc_info.bank_card_id' => bk_id)
          else
            merchant.update('cmbc_co_info.bank_card_id' => bk_id)
          end
        else
          Debug.log resp.merge(title: 'bind, verify fail')
        end
      else
        Debug.log resp.merge(title: 'bind, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    # 测试修改信息
    def test003(merchant, bind_type)
      now = Time.current
      # data = {
      #   clientId: '000009',
      #   clientName: '张四',
      #   idType: '1',
      #   idCode: '900000199808039192',
      # }
      pm = merchant.platform_merchant
      data = merchant.cmbc_data.slice(:clientId, :clientName, :idType, :idCode).merge({ signNo: pm[:cmbc_config][:sign_no] }).compact
      if bind_type.to_s == '1'
        data.merge!({ clientId: merchant.id })
      else
        data.merge!({ clientId: merchant.id + '-co' })
      end
      doc = {
        transCode: 'SCS_T000002', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      if pm[:cmbc_config][:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          # "cmbc_info" => {
          #   "fundAccName" => "帝王洁具",
          #   "fundAcc" => "9902000008464224"
          # }
          if bind_type.to_s == '1'
            merchant.set(cmbc_info: JSON.parse(body).slice('fundAcc', 'fundAccName'))
          else
            merchant.set(cmbc_co_info: JSON.parse(body).slice('fundAcc', 'fundAccName'))
          end
        else
          Debug.log resp.merge(title: 'test003, verify fail')
        end
      else
        Debug.log resp.merge(title: 'test003, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    #查询客户信息
    def test004(merchant)
      now = Time.current
      data = {
        clientId: merchant._id,
      }
      pm = merchant.platform_merchant
      data = data.merge({ signNo: pm[:cmbc_config][:sign_no] }).compact
      doc = {
        transCode: 'SCS_Q000005', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str32, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      # response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      if pm[:cmbc_config][:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)

        if verify(resp['sgntr'], body)
          # "cmbc_info" => {
          #   "fundAccName" => "帝王洁具",
          #   "fundAcc" => "9902000008464224"
          # }
          info = JSON.parse(body)
          merchant.set(cmbc_info: {
            fundAcc: info['fundAcc'],
            fundAccName: info['fundAccName'],
            ecp_bank_branch: pm.dig(:cmbc_config, :ecp_bank_branch),
            closed: (info['signStatus'].to_s == '0' ? true : false),
          })
        else
          Debug.log resp.merge(title: 'test004, verify fail')
        end
      else
        Debug.log resp.merge(title: 'test004, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    #子账簿资金明细查询
    def test005
      now = Time.current
      data = {
        clientId: '000008',
        startDate: '20180710',
        endDate: '20180711',
      }
      doc = {
        transCode: 'SCS_Q000007', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: TEST_MCH_NO,
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data),
        body: encrypt(data)
      }
      puts '上传参数'
      puts doc
      response = HTTParty.post(MyEnv.config[:cmbc_url], body: doc)
      puts '回传body'
      puts response.body
      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'])
        puts '解析后body'
        puts body
        puts verify(resp['sgntr'], body)
      else
        puts resp
      end
    end


    #实体账号资金明细查询
    def test006(pm, data)
      now = Time.current
      # data = {
      #   accountNumber: '672043601',
      #   dateFrom: '20180710',
      #   dateTo: '20180711',
      #   pageLines: '20',
      #   pageNum: '1'
      # }
      doc = {
        transCode: 'SCS_Q000004', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: TEST_MCH_NO,
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      if pm.cmbc_config[:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)

      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          resp['body'] = body
        else
          Debug.log resp.merge(title: 'test006, verify fail')
        end
      else
        Debug.log resp.merge(title: 'test006, respCode not 00000')
      end

      resp
    end

    # 子账号交易明细分页查询
    def sub_fund_details(merchant, t, param)
      now = Time.current
      pm = merchant.platform_merchant
      data = {
        fundAcc: merchant.cmbc_info[:fundAcc],
        signNo: pm[:cmbc_config][:sign_no],
        dcFlag: t[:dcFlag],
        transDate: t[:transDate],
        transTime: t[:transTime],
        draweeAccNo: t[:draweeAccNo],
        draweeAccName: t[:draweeAccName],
        qrType: t[:qrType],
        payeeSeq: t[:payeeSeq],
        detStat: t[:detStat],
        startDate: param[:date_start],
        endDate: param[:date_end],
        startNum: param[:page_no],
        TotalNum: param[:page_size],
      }.compact_blank
      doc = {
        transCode: 'SCS_Q000009', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      if pm.cmbc_config[:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end

      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          resp['body'] = Json(body)
        else
          Debug.log resp.merge(title: 'sub_fund_details, verify fail')
        end
      else
        Debug.log resp.merge(title: 'sub_fund_details, respCode not 0000')
      end
      { req_doc: doc, resp_doc: resp }
    end

    # 更改子账号状态
    def change_status(merchant, stat)
      now = Time.current
      pm = merchant.platform_merchant
      data = {
        fundAcc: merchant.cmbc_info[:fundAcc],
        signNo: pm[:cmbc_config][:sign_no],
        stat: stat,
      }
      doc = {
        transCode: 'SCS_T000011', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      if pm.cmbc_config[:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end

      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        if stat.to_i == 2
          merchant.partial_update cmbc_info: { closed: true }
        else
          merchant.partial_update cmbc_info: { closed: false }
        end
        merchant.reload
      else
        Debug.log resp.merge(title: 'change_status, respCode not 0000')
      end
      { req_doc: doc, resp_doc: resp }
    end

    # 销户
    def close(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      data = {
        fundAcc: merchant.cmbc_info[:fundAcc],
        signNo: pm[:cmbc_config][:sign_no]
      }
      doc = {
        transCode: 'SCS_T000007', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      if pm.cmbc_config[:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end

      resp = JSON.parse(response.body)
      if resp['respCode'] == '0000'
        merchant.partial_update cmbc_info: { closed: true }
        merchant.reload
      else
        Debug.log resp.merge(title: 'close, respCode not 0000')
      end
      { req_doc: doc, resp_doc: resp }
    end

    # 推送账单至分销易，需要通知他们去取
    def pooul2ecp_notify pm, file_name, w_date
      now = Time.current
      data = {
        fileDate: w_date.strftime('%Y%m%d'),
        fileName: file_name,
        fileToken: 'scs_merchant_' + file_name,
      }
      doc = {
        transCode: '73402MFTR', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      url = pm[:cmbc_config][:ecp_url].sub('httpMhtInFwd', 'httpSecuService')
      if pm.cmbc_config[:ecp_pfx]
        response = HTTParty.post(url, body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(url, body: doc)
      end
      resp = JSON.parse(response.body)
      Debug.log({ title: 'pooul2ecp_notify', merchant_id: pm.id, url: url, req_doc: doc, req_data: data, resp_doc: resp }) unless resp[:respStatus] == 'S'
    end

    CMBC_YQ_CREATE_XML_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312"?>
      <CMBC header="100" version="100" security="none" lang="chs" trnCode="B2EVirtualAcctMngt">
        <requestHeader>
          <dtClient>%{curr_ts}</dtClient>
          <clientId>%{client_id}</clientId>
          <userId>%{user_id}</userId>
          <userPswd>%{user_password}</userPswd>
          <language>chs</language>
          <appId>nsbdes</appId>
          <appVer>201</appVer>
        </requestHeader>
        <xDataBody>
          <trnId>%{curr_ts2}</trnId>
          <cltcookie/>
          <insId>%{curr_ts2}</insId>
          <OperFlag>0</OperFlag>
          <AcNo>%{acnt_no}</AcNo>
          <VirtualAcNo>%{virtual_ac_no}</VirtualAcNo>
          <VirtualAcName>%{virtual_name}</VirtualAcName>
          <InitAmount>0</InitAmount>
          <ExceedLimit>0</ExceedLimit>
          <Inherit>0</Inherit>
          <AccrualFlag>1</AccrualFlag>
          <CreditRateType>0</CreditRateType>
          <CreditRate>0</CreditRate>
          <CreNum/>
          <CreditAmount1/>
          <CreditRate1/>
          <CreditAmount2/>
          <CreditRate2/>
          <CreditAmount3/>
          <CreditRate3/>
          <CreditAmount4/>
          <CreditRate4/>
          <CreditAmount5/>
          <CreditRate5/>
          <AccrualMode>0</AccrualMode>
          <DebitRateType/>
          <DebitRate/>
          <DebNum/>
          <DebitAmount1/>
          <DebitRate1/>
          <DebitAmount2/>
          <DebitRate2/>
          <DebitAmount3/>
          <DebitRate3/>
          <DebitAmount4/>
          <DebitRate4/>
          <DebitAmount5/>
          <DebitRate5/>
        </xDataBody>
      </CMBC>
    EOH
    # 智能账簿创建虚拟账户
    def test007 merchant, virtual_ac_no
      yq_config = merchant.platform_merchant[:yq_config]

      cmbc_data = {
        curr_ts: Time.current.strftime('%F %T'),
        curr_ts2: Time.current.strftime('%Y%m%d%H%M%S'),
        virtual_ac_no: virtual_ac_no,
        virtual_name: merchant.business[:short_name],
      } + yq_config.symbolize_keys.slice(:client_id, :user_id, :user_password, :acnt_no)

      xml = format(CMBC_YQ_CREATE_XML_TPL, cmbc_data)
      url = CMBC_AUTH_URL_TMPL % yq_config[:auth_url]
      res = HTTParty.post url, body: xml.encode('GBK')
      r = Hash.from_xml res.body.sub('GB2312', 'GBK')

      if r.dig('CMBC', 'responseHeader', 'status', 'code') == '0'
        merchant.update(cmbc_yq: {
          virtual_num: yq_config[:acnt_no] + virtual_ac_no,
          virtual_ac_no: virtual_ac_no,
          virtual_name: yq_config[:acnt_name]
        })
      else
        Debug.log title: 'cmbc_yq_create', resp: r
      end
    end

  end
end
