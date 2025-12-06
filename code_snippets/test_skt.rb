require 'rjb'
require 'httparty'
require 'pry'
# require 'rest-client'
require 'openssl'
require 'csv'
require 'json/jwt'

# /cmbc/skt/证书 需要上传至服务器
# UAT: https://ecptest.cmbc.com.cn:10061/ecp/httpMhtInFwdWs
# VT: https://ecptest.cmbc.com.cn:10060/ecp/httpMhtInFwdWs

# 测试环境参数
# @url = 'https://ecptest.cmbc.com.cn:10061/ecp/httpMhtInFwdWs'
# @mch_no = '3300000800010041'
# @sign_no = '01202109271531400000'
# @account_name = '袁洋八'
# @account_no = '614243697'
# @cer = '/js/websites/szpl-master/cmbc/skt/cmbcTest.cer'
# @sm2 = '/js/websites/szpl-master/cmbc/skt/cust0001.sm2'
# @sm2_pwd = '123abc'

# 版本环境参数
@url = 'https://ecptest.cmbc.com.cn:10060/ecp/httpMhtInFwdWs'
@mch_no = '3300000700011891'
@sign_no = '01202110081513490007'
@account_name = '姜超旋企业公司'
@account_no = '631830226'
@cer = '/js/websites/szpl-master/cmbc/skt/cmbcTest.cer'
@sm2 = '/js/websites/szpl-master/cmbc/skt/cust0001.sm2'
@sm2_pwd = '123abc'

# 生产环境参数
# @url = 'https://ecp.cmbc.com.cn:10016/ecp/httpMhtInFwdWs'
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
  doc = {
    transCode: '816010002', # 交易码
    transType: '000010', # 交易类型，默认000010
    productCode: '10030057', # 产品编码，收款通默认10030057
    version: '02', # 版本号，默认02
    reqSeq: SecureRandom.hex(12), # 请求方流水号，规则：7位商户号 + 14交易时间（yyyyMMddHHmmss）+ 3位机器号 + 8位客户自定义序号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'), # 交易发起时间戳
    transDate: now.strftime('%Y%m%d'), # 发送方交易日期
    transTime: now.strftime('%H%M%S'), # 发送方交易时间
    charset: 'UTF-8', # 默认UTF-8
    merchantNum: @mch_no, # 商户号
    systemCode: '902', # 系统编号
    # sgntr: '', # 签名
  }
  data = {
    RequestBody: {
      channel: '1402', # 渠道号，不知道是否固定，待确定
      channelSerialNo: @mch_no + SecureRandom.hex(17), # 渠道流水号，16位商户号+34位自定义流水号
      contractId: @sign_no,
      fileFlag: '1',
      opFlag: '0', # 0 - 新增  1 - 修改  2 - 注销 默认新增
      inExtendData: '', # 扩展数据
      reqlist: [
        {
          chargeCode: '1223334444', # 缴款码
          # chargerName: '', # 付款人名称
          # chargerAcct: '', # 付款人账号
          # chargerBankId: '', # 付款人开户行行号
        }
      ]
    }
  }

  doc[:sgntr] = sign(data)
  doc[:body] = encrypt(data)
  puts '请求报文'
  puts doc.to_json
  puts data.to_json
  response = HTTParty.post(@url, body: doc, verify: true, p12: File.read('cmbc/skt/RSA_2048.pfx'), p12_password: 'cmbc1234', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '响应报文'
  puts response.body
  context = JSON.parse(response.body)
  if context['respStatus'] == 'S'
    body = decrypt(context['body'])
    puts '验签结果'
    puts verify(context['sgntr'], body)
    body = JSON.parse(body)
    puts '响应报文明文'
    puts body
  else
    puts context
  end
end

# test001

# 测试余额变动通知
def test002
  # context = {
  #   :charset=>"UTF-8",
  #   :transTime=>"111205406",
  #   :channelNumber=>nil,
  #   :merchantNum=>"3300000800010041",
  #   :channelType=>nil,
  #   :remark=>nil,
  #   :reqTime=>"20220314111205406",
  #   :source=>nil,
  #   :reserve2=>nil,
  #   :operNo=>nil,
  #   :body=>"MIIDOAYKKoEcz1UGAQQCA6CCAygwggMkAgECMYGdMIGaAgECgBQ8IO/t2ZD9u+4lH/lRAO/5z2zQfTANBgkqgRzPVQGCLQMFAARwpWU/We4TemB5OpVu3I0VXDhmyFnXIwA1OMzBBXROsGWsvK9h58XcTN9Ahc5fOPGjCWOXzaKXRp4lnk6LmDYc+XK3xNtlCZktXMwDo2v6hUcbPp03yuhG1my+P7ho39nV5hwLdxpyoG8FPSidCt/QZjCCAn0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQbELLO7zETwrti2VxTt2z64CCAlDNYgASKrU80K1aPt4gepea2SplDnU4vgXSG1hxGJTv9qbt1hpZr/UnZgTF9QYibgXVZ64wodUY/1Xat9txbkfpJhGqEeFwNSanG4jv+jhPDO0v64T7szwk2MIWSV3qYVUZ4osoJi9yOyNSh+n6qf4Y4LMYvupApmUS+iGAbxYnji9J49D+HrjRmB5ISldxYEuWwyga/u5yDdMo4okCUf0J4L3uLEjLXQQCldirc9gwKOwx46ARRT/m6WPoeeOfgmwtAGDroXGyjEZAaGZyWPPm7dAwwcuQRu3b7rXJdZsFkjgjibFgfwx73CVB+XYo0lU7hps29Sg9ioyCPSb4y220QPO0PbW28W7A3aHrGMAHiCibCqDUrCYBq529YsltF0w234w785iomr4ES+hGV6/qti9cI0ET7XuGB6Heb1d3nc9y3YVGlrlxSLXRZXijj9wPBYixak9OB1jWM7GZUSL31eBKsvEhPAssSlRq5z6AxsDcytisl6NVqIXgfNDREvEYQ1cAfGp6AFmGfMbFUls2cROiWgIqEJfUFkc+mWkuH49yJS29bFz4U1LQEbSI0DCAtD8ZY6GbDB6ZulnlzyMxRXiFs3km8n92wiX0SDL91pzkdd0VDkyrdOmfnxqk+u7AcR5aRDKq66LJGBRlWaN8ycrQVr8agYvQd20k/0Xgat6U3VTSTtp2RCL+sJKUwLzALhugZxqJVBVZme3W9QXFQV6LIEGFhGWH3kLA+FJNj/PvgNvC0245pe7wexfnDEZ1ufYY8zETgwU1onMMOSJG",
  #   :version=>"02",
  #   :reqSeq=>"G0801202203141112055126G08005125",
  #   :transType=>"000000",
  #   :systemCode=>"G08",
  #   :securityType=>nil,
  #   :transDate=>"20220314",
  #   :reserve=>nil,
  #   :transCode=>"902010008",
  #   :sgntr=>"MEQCIAa7sflx8Z67a/TjWjvEAU+7apONJUWjK5GOmJnSJbdLAiA4vhmPxtxMPiBz5fMSh3lAT2KhpQwxS3I1Aoes5CkuKg==",
  #   :branchNo=>nil
  # }
  context = {:charset=>"UTF-8", :transTime=>"162423269", :channelNumber=>nil, :merchantNum=>"3300000700011891", :channelType=>nil, :remark=>nil, :reqTime=>"20220318162423269", :source=>nil, :reserve2=>nil, :operNo=>nil, :body=>"MIIDuAYKKoEcz1UGAQQCA6CCA6gwggOkAgECMYGdMIGaAgECgBQ8IO/t2ZD9u+4lH/lRAO/5z2zQfTANBgkqgRzPVQGCLQMFAARw071wtKITsWyN5AT29o2UWvHt9HA8roevXfn476vvE9mxCEp89D6vIfU/xSGR9wRFs3pAg8W1dontfum0+Gi1IsRmXRpnM7hkqZQdZ1g+sUjOGy2pblFq0f/NepbU+MAtDnPik1ltaWGZBK2APbL7azCCAv0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQu+DotKUWmGotHWn3Ozfbr4CCAtBXln/TEFDlhIGv0y/hAQRZm4dLRmIos+Aoj40yz6QFr/UQk6JrD8KQG54h8QkiUsVRxZTPsySQpYZNpvRktRBotZ+SeBFdn6DCEKGhJJxs0tMzkkvqRlP3/k7YL5wUW/IZ6Km+XdKFIXIF24BbfZRLx2O55EOlSFkKlX+9tW4XBB3kQXkrVN4dJ6e7XQwISGRYwwjhL8JDEsFqaT2BOpUm8leK45E3HXtIQF77kb8MYVm+ckgo2jUCx5RWvPRUofPE+1au0B3OIgA5IUKmGui8c5JAu9oMNkTNE3a2pUiO18qrAuFmQnAmFfCldfdY2mANwV5itqT9vOkrghwDnYJOuxwR8fRtjSeXZW9mWoAb6XgOnKtnAheIYDsuO2s6qJgGSJE6mmXuWKT8kVFc+FMicJEbAmb1txrOaV9L6y1w7o3lmKSKYMz5VWN3pSW/DDWgYFRnhYOFkAxOMk7+n/929QEYTPex92OefbRMWVxlXWkE/2Y+GzkWpr45dl8HtRBuAAqkMFUyiNI1mytI4/9IfJUS267lE/apcC+sX/ZjvQMgLb1e7T0EinBvOcV2DhBCSkbn5Gb/KDJnKNVZNnXjGpTHiZ5h3+xwcdQZl44GmH3FFJvQD8eAw9ImEgCxaDyy+wcVTFe8myiuMH6OZvP6gnDedIpn4lKtNJwBdZlHvjWc9u7bFq36subKH7hV9FB8rfiYxrB5fbTcIyDDO1unuDogH/pBzBmk/5VItrFOE84b12RFV9iECRk2g7J4Itr0VQlntb2g6AhqyYri3iipgyPYtb7mREtaFbmTIEHF5+IWgR+YTDDmhiPhzoOEfQ9sJvt/CVbKsWtVVmgWZONB9qiY4OpIL3abTEfZrHDoODueK+ugc+pczp1njxXBnlu07Qyg1+vLvFOrhW7kATj8NonN9fbPxy76mXw2If8mYm1kdjZPRWw6KGImsqlpZIQ=", :version=>"02", :reqSeq=>"G0801202203181624235589G08095588", :transType=>"000000", :systemCode=>"G08", :securityType=>nil, :transDate=>"20220318", :reserve=>nil, :transCode=>"902010008", :sgntr=>"MEYCIQCXnESDGz9YrmxJO61tDgZ3Dl7u0YOPJH1tBaT9Y3mF5wIhAIwV/OpUsUrTot9tCqHe7Hp5MpfzaVYqw+PCKE0NJS8Z", :branchNo=>nil}
  body = decrypt(context[:body])
  puts '验签结果'
  puts verify(context[:sgntr], body)
  body = JSON.parse(body)
  puts '响应报文'
  puts body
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
  doc = {
    transCode: '816010001', # 交易码
    transType: '000010', # 交易类型，默认000010
    productCode: '10030057', # 产品编码，收款通默认10030057
    version: '02', # 版本号，默认02
    reqSeq: SecureRandom.hex(12), # 请求方流水号，规则：7位商户号 + 14交易时间（yyyyMMddHHmmss）+ 3位机器号 + 8位客户自定义序号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'), # 交易发起时间戳
    # transDate: now.strftime('%Y%m%d'), # 发送方交易日期
    transTime: now.strftime('%H%M%S'), # 发送方交易时间
    charset: 'UTF-8', # 默认UTF-8
    merchantNum: @mch_no, # 商户号
    systemCode: '902', # 系统编号
    # sgntr: '', # 签名
  }
  data = {
    RequestBody: {
      originatePartyId: '2800', # 机构号，不知道是否固定，待确定，2800/0001
      retMode: '0', # 结果类型，0-报文，1-文件
      channel: '1402', # 渠道号，不知道是否固定，待确定
      channelSerialNo: @mch_no + SecureRandom.hex(17), # 渠道流水号，16位商户号+34位自定义流水号
      contractId: @sign_no,
      chargeCode: '991234561',
      channelDate: now.strftime('%Y%m%d'),
      transDate: '20220318',
      # startDate: '20220310',
      # endDate: '20220315',
      startNum: '1',
      TotalNum: '10',
      # detStat: '20',
    }
  }

  doc[:sgntr] = sign(data)
  doc[:body] = encrypt(data)
  puts '请求报文'
  puts doc.to_json
  puts data.to_json
  response = HTTParty.post(@url, body: doc, verify: true, p12: File.read('cmbc/skt/RSA_2048.pfx'), p12_password: 'cmbc1234', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '响应报文'
  puts response.body
  context = JSON.parse(response.body)
  if context['respStatus'] == 'S'
    body = decrypt(context['body'])
    puts '验签结果'
    puts verify(context['sgntr'], body)
    # body = JSON.parse(body)
    puts '响应报文明文'
    puts body
  else
    puts context
  end
end

# test003

# ruby code_snippets/test_skt.rb
