require 'httparty'
require 'active_support/all'
require 'rjb'

'2800001800000014' # 温州电影发行放映公司(一级商户)
'01201912101714330011' # 支付分账产品签约编号

'2800000700000019' # 杭州科链科技有限公司(二级商户)
'01201912101735480012' # 支付分账产品签约编号

'2800001800000189' # 温州恒隆影城有限公司(二级商户)
'01201912101735570013' # 支付分账产品签约编号

# 付款测试账号相关

# 民生银行  行号 ： 305100000013
# 户名: 刘明亮1
# 卡号:6226223302413516
# 证件号: 610481195007136979
# 手机号: 18751359010 
 
# 户名:薪192
# 卡号:6226203300401820
# 证件号:152127197707123832
# 手机号: 13511010292

@url = 'http://111.205.207.143:28380/pay/trans/service.do'

@merchantNum = '2800001800000014'

Common_Data = {
  version: 'v1.0',
  source: 'PC',
  merchantNum: @merchantNum,
  merchantSeq: @merchantNum + '0_0_0_0_0_' + SecureRandom.hex(12),
  transDate: Time.now.strftime('%Y%m%d'),
  transTime: Time.now.strftime('%H%M%S%L'),
  # transCode: '',
  securityType: 'SM203',
  # businessContext: '',
}

def sign data
  jar_path = Dir.glob("jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import('java.lang.String')
  su = Rjb::import("cfca.util.SignatureUtil2")
  ku = Rjb::import("cfca.util.KeyUtil")
  mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  priKey = ku.getPrivateKeyFromSM2('/js/websites/szpl-master/cert/sfy_wenzhou.sm2', '123123')
  sign_util = su.new
  sign_bytes = str.new_with_sig('Ljava.lang.String;', data.to_json).getBytes("UTF8")
  sign = sign_util.p1SignMessage(mechanism.SM3_SM2, sign_bytes, priKey, session)

  sign
end

def encrypt context
  jar_path = Dir.glob("jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import('java.lang.String')
  xc = Rjb::import("cfca.x509.certificate.X509Cert")
  xc_helper = Rjb::import("cfca.x509.certificate.X509CertHelper")
  mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")
  envelope_util = Rjb::import("cfca.util.EnvelopeUtil")

  cert = File.read(File.expand_path('/js/websites/szpl-master/cert/sfy_cmbc.cer', __FILE__))
  xc_instance = xc.new(cert)

  data_bytes = str.new_with_sig('Ljava.lang.String;', context.to_json).getBytes("UTF8")
  body_context = envelope_util.envelopeMessage(data_bytes, mechanism.SM4_CBC, [xc_instance])

  Base64.encode64(body_context).gsub(/\n/, '')
end

def decrypt body
  jar_path = Dir.glob("jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import("java.lang.String")
  ku = Rjb::import("cfca.util.KeyUtil")
  cu = Rjb::import("cfca.util.CertUtil")
  eu = Rjb::import("cfca.util.EnvelopeUtil")

  sm2_path = str.new_with_sig('Ljava.lang.String;', '/js/websites/szpl-master/cert/sfy_wenzhou.sm2')
  sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  sm2Pass = str.new_with_sig('Ljava.lang.String;', '123123')

  priKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass);
  cert = cu.getCertFromSM2(sm2_bytes);

  base64Bytes = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  sourceData = eu.openEvelopedMessage(base64Bytes, priKey, cert, session);
  sourceData = sourceData.force_encoding('UTF-8')
  JSON.parse(sourceData)
end

def verify sgntr, body
  jar_path = Dir.glob("jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import("java.lang.String")
  xc = Rjb::import("cfca.x509.certificate.X509Cert")
  su = Rjb::import("cfca.util.SignatureUtil2")
  mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  cert = File.read(File.expand_path('/js/websites/szpl-master/cert/sfy_cmbc.cer', __FILE__))
  xc_instance = xc.new(cert)
  pubKey = xc_instance.getPublicKey()

  plain = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  sign = str.new_with_sig('Ljava.lang.String;', sgntr).getBytes("UTF8")
  sign_util = su.new
  result = sign_util.p1VerifyMessage(mechanism.SM3_SM2, plain, sign, pubKey, session)

  result
end

def pay
  data = {
    defaultTradeType: '30010018', # 交易子类型
    contractId: '01201912101714330011', # 签约编码
    subject: 'test', # 交易标题
    body: 'test', # 交易详情
    currencyCode: 'RMB', # 币种
    amount: '1.00', # 金额，元
    bizType: '6001', # 产品类型，固定为空
    draweeAccType: '1', # 付款账户类型 1:借记卡
    draweePartyId: '305100000013', # 付款账户开户行
    draweePartyName: '中国民生银行', # 付款账户开户行名
    draweeAccNo: '6226223302413516', # 付款人账号
    draweeAccName: '刘明亮1', # 付款人名称
    draweeCertType: 'ZR01', # 付款人证件类型，身份证
    draweeCertNo: '610481195007136979', # 付款人证件号码
    draweeMobileTel: '18751359010', # 手机号
    draweeCheckCode: '', # 手机验证码
    notifyUrl: 'http://api-dev.pooul.com/debug/info', # 后台通知地址
    prodList: [
      {
        prodAmt: '0.01',
        inateMeroChannelSerialNo: '2800000700000019' + '0_0_0_0_0_' + SecureRandom.hex(12),
        inateMero: '2800000700000019',
        inateContractId: '01201912101735480012',
      },
      {
        prodAmt: '0.09',
        inateMeroChannelSerialNo: '2800001800000189' + '0_0_0_0_0_' + SecureRandom.hex(12),
        inateMero: '2800001800000189',
        inateContractId: '01201912101735570013',
      }
    ].to_json
  }

  sign = sign(data)
  d = { body: data.to_json, sign: sign }
  businessContext = encrypt(d)

  doc = Common_Data.merge({
    transCode: 'PAY_T030',
    businessContext: businessContext,
  })

  puts doc

  resp = HTTParty.post(@url, body: doc, headers: { 'content-type' => 'application/x-www-form-urlencoded' })
  json = JSON.parse(resp.body)
  if json['gateReturnType'] == 'S'
    businessContext = json['businessContext']
    context = decrypt(Base64.decode64(businessContext))
    puts context['body']
    puts verify(context['sign'], context['body'])
  else
    puts json
  end
end

pay
