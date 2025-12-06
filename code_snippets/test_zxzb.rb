require 'rjb'
require 'httparty'
require 'pry'
# require 'rest-client'
require 'openssl'
require 'csv'
require 'json/jwt'

# # 测试环境(UAT)参数
# @url = 'https://111.205.207.144:7002/ecp/httpMhtInFwd'
@url = 'https://ecptest.cmbc.com.cn:10061/ecp/httpMhtInFwd'
# @mch_no = '3300001000004834'
# @account_no = '672043601'
@mch_no = 'zxzb2020122901'
@sign_no = '01202012300943460003'
@account_name = '对公客户111809'
@account_no = '653256168'

# 版本环境参数
# # @url = 'https://111.205.207.141:7002/ecp/httpMhtInFwd' # 版本环境
# @url = 'https://ecptest.cmbc.com.cn:10062/ecp/httpMhtInFwd'
# @mch_no = '3300000900001182'
# @account_name = '倪川林龙帅'
# @account_no = '636265460'
# @mch_no = '0300000800000093'
# @account_name = '深圳市普尔瀚达科技有限公司'
# @account_no = '630007099'
# @cer = '../../cmbc/certs/bankcertsm2.cer'
# @sm2 = '../../cmbc/certs/corp.sm2'
@cer = '/js/websites/szpl-master/cmbc/certs/bankcertsm2-2020.cer'
@sm2_pwd = '123abc'
# @pfx = '/js/websites/szpl-master/cmbc/certs/RSA_2048.pfx'
@pfx = '/js/websites/data/platform_merchant_certs/3953829013548027.pfx'
@pfx_pwd = 'cmbc1234'

# 生产环境参数
# @url = 'https://ecp.cmbc.com.cn:10010/ecp/httpMhtInFwd'
# @url = 'https://ecp.cmbc.com.cn:10016/ecp/httpMhtInFwd'
# @mch_no = '0300001800000033'
# @account_name = '乐宝云天'
# @account_no = '630164251'
# @cer = '../../cmbc/ecp_pro/cmbc.cer'
# @sm2 = '/Users/bigbing/workspace/pooul/pooul_middle/cmbc/ecp_pro/lebaoyuntian.sm2'
# @sm2_pwd = 'caiYou0809'
# @pfx = '/Users/bigbing/workspace/pooul/pooul_middle/cmbc/ecp_pro/lebaoyuntian.pfx'
# @pfx_pwd = 'Gogo9999'



# 加密
def encrypt body
  # jar_path = Dir.glob("../../cmbc/jars/*.jar").join(':')
  # jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  # jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  # jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  # session = jc.getInstance.openSession(jc.JSOFT_LIB)

  # str = Rjb::import('java.lang.String')
  # xc = Rjb::import("cfca.x509.certificate.X509Cert")
  # mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")
  # envelope_util = Rjb::import("cfca.util.EnvelopeUtil")

  # cert = File.read(File.expand_path(@cer, __FILE__))
  # xc_instance = xc.new(cert)

  # data_bytes = str.new_with_sig('Ljava.lang.String;', body.to_json).getBytes("UTF8")
  # body_context = envelope_util.envelopeMessage(data_bytes, mechanism.SM4_CBC, [xc_instance], session)

  # body_context

  doc = { public_cert: File.read(@cer), body: body.to_json }
  HTTParty.post('http://172.18.183.146:9988' + '/api/ecp/encrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
end

def sign body
  # jar_path = Dir.glob("../../cmbc/jars/*.jar").join(':')
  # jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  # jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  # jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  # session = jc.getInstance.openSession(jc.JSOFT_LIB)

  # str = Rjb::import('java.lang.String')
  # su = Rjb::import("cfca.util.SignatureUtil2")
  # ku = Rjb::import("cfca.util.KeyUtil")
  # mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  # sm2_path = str.new_with_sig('Ljava.lang.String;', @sm2)
  # sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  # sm2Pass = str.new_with_sig('Ljava.lang.String;', @sm2_pwd)
  # custPrivateKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)

  # sign_util = su.new
  # sign_util.setSm2WithZFlag(true);
  # sign_bytes = str.new_with_sig('Ljava.lang.String;', body.to_json).getBytes("UTF8")
  # sgntr = sign_util.p1SignMessage(mechanism.SM3_SM2, sign_bytes, custPrivateKey, session)

  # sgntr

  doc = { merchant_id: '3953829013548027', key_pass: @sm2_pwd, body: body.to_json }
  HTTParty.post('http://172.18.183.146:9988' + '/api/ecp/sign', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
end

def decrypt body
  # jar_path = Dir.glob("../../cmbc/jars/*.jar").join(':')
  # jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  # jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  # jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  # session = jc.getInstance.openSession(jc.JSOFT_LIB)

  # str = Rjb::import("java.lang.String")
  # ku = Rjb::import("cfca.util.KeyUtil")
  # cu = Rjb::import("cfca.util.CertUtil")
  # eu = Rjb::import("cfca.util.EnvelopeUtil")

  # sm2_path = str.new_with_sig('Ljava.lang.String;', @sm2)
  # sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  # sm2Pass = str.new_with_sig('Ljava.lang.String;', @sm2_pwd)
  # priKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)

  # cert = cu.getCertFromSM2(@sm2)

  # base64Bytes = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  # decryptBytes = eu.openEvelopedMessage(base64Bytes, priKey, cert, session)

  # decryptBytes.force_encoding('UTF-8')

  doc = { merchant_id: '3953829013548027', key_pass: @sm2_pwd, body: body }
  HTTParty.post('http://172.18.183.146:9988' + '/api/ecp/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
end

def verify sgntr, body
  # jar_path = Dir.glob("../../cmbc/jars/*.jar").join(':')
  # jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  # jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  # jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  # session = jc.getInstance.openSession(jc.JSOFT_LIB)

  # str = Rjb::import("java.lang.String")
  # xc = Rjb::import("cfca.x509.certificate.X509Cert")
  # su = Rjb::import("cfca.util.SignatureUtil2")
  # mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  # cert = File.read(File.expand_path(@cer, __FILE__))
  # xc_instance = xc.new(cert)
  # pubKey = xc_instance.getPublicKey()

  # plain = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  # sign = str.new_with_sig('Ljava.lang.String;', sgntr).getBytes("UTF8")
  # sign_util = su.new
  # sign_util.setSm2WithZFlag(true);
  # result = sign_util.p1VerifyMessage(mechanism.SM3_SM2, plain, sign, pubKey, session)

  # result

  doc = { public_cert: File.read(@cer), sgntr: sgntr, body: body }
  HTTParty.post('http://172.18.183.146:9988' + '/api/ecp/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
end

# 请求
def request params
  puts params

  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts params
  # response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  # response = HTTParty.post(@url, body: params, p12: File.read(@pfx), p12_password: @pfx_pwd, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  response = HTTParty.post(@url, body: params, p12: File.read(@pfx), p12_password: @pfx_pwd, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    body = decrypt(context['body'])
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
end

# 实账户信息查询
def test001
  now = Time.now
  data = {
    customerSignId: @sign_no,
    acctNo: @account_no,
  }
  params = {
    transCode: 'EIST_Q01000301', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '911', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  request(params)
end

# test001

# 子账簿开立申请
def test002
  now = Time.now
  data = {
    customerSignId: @sign_no,
    acctNo: @account_no,
  }
  params = {
    transCode: 'EIST_T01000401', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '911', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  request(params)
end

test002

















