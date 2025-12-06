require 'httparty'
require 'active_support/all'
require 'openssl'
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

@pri_path = '/Users/bigbing/workspace/pooul/pooul_middle/cmbc/ypl_certs/ydt.pem'

@pri = OpenSSL::PKey::RSA.new(File.read(@pri_path))
@pub = OpenSSL::X509::Certificate.new(File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/ypl_certs/efps.cer')).public_key
MAX_ENCRYPT_LENGTH = 245 # RSA最大加密明文大小
MAX_DECRYPT_LENGTH = 256 # RSA最大解密密文大小

def sign data
  digest = OpenSSL::Digest::SHA256.new
  Base64.strict_encode64(@pri.sign(digest, data))
end

def verify data, signature
  digest = OpenSSL::Digest::SHA256.new
  @pub.verify(digest, Base64.strict_decode64(signature), data)
end

def encrypt(data)
  bytes_array = data.unpack("C*")
  input_length = bytes_array.length

  encryt_str, offset, i = "", 0, 0
  begin
    encryt_bytes = bytes_array[offset, MAX_ENCRYPT_LENGTH]
    encryt_str << @pub.public_encrypt(encryt_bytes.pack("C*")) # 加密
    offset = (i += 1) * MAX_ENCRYPT_LENGTH
  end while input_length - offset > 0

  Base64::strict_encode64(encryt_str)
end

#分段解密
def decrypt(key, message)
  bytes_array = Base64::decode64 message
  input_length = bytes_array.length

  decryt_str, offset, i = "", 0, 0
  begin
    decryt_bytes = bytes_array[offset, MAX_DECRYPT_LENGTH]
    decryt_str << key.private_decrypt(decryt_bytes) # 解密，这里可能要unpack下，private_decrypt方法接收的是string
    offset = (i += 1) * MAX_DECRYPT_LENGTH
  end while input_length - offset > 0

  decryt_str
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
