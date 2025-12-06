require 'rjb'
require 'httparty'
require 'pry'
# require 'rest-client'
require 'openssl'
require 'csv'
require 'json/jwt'

# # 测试环境参数
@url = 'https://wxpay.cmbc.com.cn/mobilePlatform'
@mch_no = '3300000600016352'
@sign_no = '01202110291122480012'
@account_name = '毕八琦企业公司'
@account_no = '615816125'
@cer = '/js/websites/szpl-master/cmbc/ddsyt/cmbcTest.cer'
@sm2 = '/js/websites/szpl-master/cmbc/ddsyt/cust0001.sm2'
@sm2_pwd = '123abc'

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
  jar_path = Dir.glob("cmbc/jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import('java.lang.String')
  xc = Rjb::import("cfca.x509.certificate.X509Cert")
  mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")
  envelope_util = Rjb::import("cfca.util.EnvelopeUtil")

  cert = File.read(File.expand_path(@cer, __FILE__))
  xc_instance = xc.new(cert)

  data_bytes = str.new_with_sig('Ljava.lang.String;', body.to_json).getBytes("UTF8")
  body_context = envelope_util.envelopeMessage(data_bytes, mechanism.SM4_CBC, [xc_instance], session)

  body_context
end

def sign body
  jar_path = Dir.glob("cmbc/jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import('java.lang.String')
  su = Rjb::import("cfca.util.SignatureUtil2")
  ku = Rjb::import("cfca.util.KeyUtil")
  mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  sm2_path = str.new_with_sig('Ljava.lang.String;', @sm2)
  sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  sm2Pass = str.new_with_sig('Ljava.lang.String;', @sm2_pwd)
  custPrivateKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)

  sign_util = su.new
  # sign_util.setSm2WithZFlag(true);
  sign_bytes = str.new_with_sig('Ljava.lang.String;', body.to_json).getBytes("UTF8")
  sgntr = sign_util.p1SignMessage(mechanism.SM3_SM2, sign_bytes, custPrivateKey, session)

  sgntr
end

def decrypt body
  jar_path = Dir.glob("cmbc/jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import("java.lang.String")
  ku = Rjb::import("cfca.util.KeyUtil")
  cu = Rjb::import("cfca.util.CertUtil")
  eu = Rjb::import("cfca.util.EnvelopeUtil")

  sm2_path = str.new_with_sig('Ljava.lang.String;', @sm2)
  sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  sm2Pass = str.new_with_sig('Ljava.lang.String;', @sm2_pwd)
  priKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)

  cert = cu.getCertFromSM2(@sm2)

  base64Bytes = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  decryptBytes = eu.openEvelopedMessage(base64Bytes, priKey, cert, session)

  decryptBytes.force_encoding('UTF-8')
end

def verify sgntr, body
  jar_path = Dir.glob("cmbc/jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import("java.lang.String")
  xc = Rjb::import("cfca.x509.certificate.X509Cert")
  su = Rjb::import("cfca.util.SignatureUtil2")
  mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  cert = File.read(File.expand_path(@cer, __FILE__))
  xc_instance = xc.new(cert)
  pubKey = xc_instance.getPublicKey()

  plain = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  sign = str.new_with_sig('Ljava.lang.String;', sgntr).getBytes("UTF8")
  sign_util = su.new
  # sign_util.setSm2WithZFlag(true);
  result = sign_util.p1VerifyMessage(mechanism.SM3_SM2, plain, sign, pubKey, session)

  result
end

# 测试签约
def test001
  now = Time.now
  url = @url + '/bill/samPayerSubAcctManage.do'
  data = {
    platformId: @mch_no,
    merchantNo: @sign_no,
    operType: '01',
    merSerialNo: SecureRandom.hex(16),
    partnerName: '12341234',
    accName: '测试1',
    phoneId: '13728806667',
  }

  doc = { sign: sign(data), body: data.to_json }
  puts '请求报文'
  puts doc

  context = encrypt(doc)
  params = {
    businessContext: context,
  }
  # puts params
  response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })

  # puts response.body
  context = JSON.parse(response.body)
  if context['gateReturnType'] == 'S'
    body = decrypt(context['businessContext'])
    body = JSON.parse(body)
    puts '响应报文'
    puts JSON.parse(body['body'])
    puts '验签结果'
    puts verify(body['sign'], body['body'])
  else
    puts context
  end
end

# test001

# 测试余额变动通知
def test002
  params = {
    'context' => 'MIIDqAYKKoEcz1UGAQQCA6CCA5gwggOUAgECMYGdMIGaAgECgBSxDcEcZg3GtAgB6HpVQYKHZKKovjANBgkqgRzPVQGCLQMFAARwfaV+PPvRI+tDtxBeIqmaixzR7m1RQ+xpcHZSw7GqZOUCvg0PCLkePkDlfC4AWkqFQZHsRybXYnHKLlToxkmyGfHDo0lv2JXcb6fgj84aVhl+KmD6ZrSULATRp/3YSvLuwsJxnk1uhHD61XfooG1z+TCCAu0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQvGPEU8z2/HNKSlGAyBEXIYCCAsD1clBnZ+pGm8L8cZrg1XH4V25P1gp7bBZlL/cfiEHPkKLIFlBSIR+nOFVjKzTJqmc0YS3E9d0OXRuIyQOq/2YP/41UxmTmRoz1I2Raue2no1fjNBcHmsURpNJ56JnEt5wAFAWtd80X1KnW0LotMUxzq9Cv18/5U3qNC3rPJHq/Gex83Sp4jMq5vYTDOOJo2uCOoieLSr+L52zwxNf2u1ucL9MUBrtyZUMejjpm3b7IgpmMJ7Yg5R48gV+nvr9UtonYp2f+wQyNE72OPGiEqB0p1xFlxiyOkIrZ5W5xYeRArjR/6tk1nHZsGOuoSPwUpbcPPpHk5CeJdRJt5m69wLjXwvZAo+oHYfi+xL2R+tgZLe98BfsCwVvW6vuDFyLVblP07LaD0iNLRZDLTkG7SgQcCCfdKRCJJsI1B+4QbSIWaDzLNSmQwhZ83ljZmjjMDE3MrfRzipuYXDg+CPe/QJhehXu94YdT/nAXh11KTJZsiLbcU5MS2SmDWPebO8v7Qcn8mV0CZCJeTo2N8SuXnkVboXFY7vXENsk06dY58aQdjCXKNpWYfR/o0cBbTWzUloB0Zi15Ca8bTXgj6ZCaMbeMlWiwlhiV4vwKU3/AUgQQhVjnG2T2SPAbszLyzFldKJjICzv+78l7LPUaWMex0NgKJYwtocisx40hpXA7E3kfjeSKq8ICUQmL3FXxAfkAn550zGP7w9Dlz++nN+Jp8VE5lcoergYQegaUk2Tex6HNWVPWQY1A2fx2iZbQn/oVhcVFdroO/jFXcGHYkrvdggFPPMsp34SV5cudWGArLBhvpmocKlSEqbAqEan0C8gFEI04DevjcBKAX/jcrtkfruiuwvEN9xUU7e0stjVA4JFz+eDoyVhYAQ4ypW3gclHQWUrseesXFpIoqvUN00xWpdbd86ofDcP49A1VIh0zRZikQw=='
  }
  body = decrypt(params['context'])
  body = JSON.parse(body)
  puts JSON.parse(body['body'])
  puts verify(body['sign'], body['body'])
  # doc = { merchant_id: '8993005652821052', key_pass: 'iGoto.1105', body: params['body'] }
  # body = HTTParty.post('http://39.108.99.144:80/api/ecp/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
  # puts body
  # puts body.encode('utf-8','GBK')
  # doc = { public_cert: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/ecp_pro/cmbc.cer'), sgntr: params['sgntr'], body: body }
  # puts HTTParty.post('http://39.108.99.144:80/api/ecp/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
end

# test002

# 测试子账簿明细查询
def test003
  now = Time.now
  url = @url + '/bill/samQrySubAccTradeDet.do'
  data = {
    platformId: @mch_no,
    merchantNo: @sign_no,
    merSerialNo: SecureRandom.hex(16),
    startDate: Date.yesterday.strftime('%Y%m%d'),
    endDate: now.strftime('%Y%m%d'),
    accNo: '9902000305389207',
    pageNo: '1',
    pageSize: '20',
  }

  doc = { sign: sign(data), body: data.to_json }
  puts '请求报文'
  puts doc

  context = encrypt(doc)
  params = {
    businessContext: context,
  }
  # puts params
  response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })

  # puts response.body
  context = JSON.parse(response.body)
  if context['gateReturnType'] == 'S'
    body = decrypt(context['businessContext'])
    body = JSON.parse(body)
    puts '响应报文'
    puts JSON.parse(body['body'])
    puts '验签结果'
    puts verify(body['sign'], body['body'])
  else
    puts context
  end
end

# test003

# 子账簿间转账
def trans
  now = Time.now
  url = @url + '/bill/samAcctTransAcct.do'
  data = {
    platformId: @mch_no,
    merchantNo: @sign_no,
    merSerialNo: SecureRandom.hex(16),
    draweeAccNo: '9902000305472078',
    draweeAccName: '5946800363810373',
    payeeAccNo: '9902000305472060',
    payeeAccName: '5758524875929970',
    tranAmount: '100000',
    summary: '内部转账测试',
  }

  doc = { sign: sign(data), body: data.to_json }
  puts '请求报文'
  puts doc

  context = encrypt(doc)
  params = {
    businessContext: context,
  }
  # puts params
  response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })

  # puts response.body
  context = JSON.parse(response.body)
  if context['gateReturnType'] == 'S'
    body = decrypt(context['businessContext'])
    body = JSON.parse(body)
    puts '响应报文'
    puts JSON.parse(body['body'])
    puts '验签结果'
    puts verify(body['sign'], body['body'])
  else
    puts context
  end
end

# trans

# 查询余额
def query_balance
  now = Time.now
  url = @url + '/bill/samQryBalance.do'
  data = {
    platformId: @mch_no,
    merchantNo: @sign_no,
    merSerialNo: SecureRandom.hex(16),
    accType: '01',
    accNo: '9902000305472060',
    pageNo: '1',
    pageSize: '10',
  }

  doc = { sign: sign(data), body: data.to_json }
  puts '请求报文'
  puts doc

  context = encrypt(doc)
  params = {
    businessContext: context,
  }
  # puts params
  response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })

  # puts response.body
  context = JSON.parse(response.body)
  if context['gateReturnType'] == 'S'
    body = decrypt(context['businessContext'])
    body = JSON.parse(body)
    puts '响应报文'
    puts JSON.parse(body['body'])
    puts '验签结果'
    puts verify(body['sign'], body['body'])
  else
    puts context
  end
end

# query_balance

# 获取回执单
def test004
  now = Time.now
  url = @url + '/bill/samTransReceipt.do'
  data = {
    platformId: @mch_no,
    merchantNo: @sign_no,
    merSerialNo: SecureRandom.hex(16),
    startDate: '20220323',
    endDate: '20220323',
    accNo: '9902000305472078',
    detSeq: '0507eee445f6cb960486d8990102AB35',
  }

  doc = { sign: sign(data), body: data.to_json }
  puts '请求报文'
  puts doc

  context = encrypt(doc)
  params = {
    businessContext: context,
  }
  # puts params
  response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })

  # puts response.body
  context = JSON.parse(response.body)
  if context['gateReturnType'] == 'S'
    body = decrypt(context['businessContext'])
    body = JSON.parse(body)
    puts '响应报文'
    puts JSON.parse(body['body'])
    puts '验签结果'
    puts verify(body['sign'], body['body'])
  else
    puts context
  end
end

# test004

# ruby code_snippets/test_ddsyt.rb
