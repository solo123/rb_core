require 'openssl'
require 'httparty'
require 'active_support/all'
require 'json/jwt'

@url = 'https://test.infoulink.com:60010'
@pri_path = '/js/websites/szpl-master/cmbc/ddy/test.pem'
@cer_path = '/js/websites/szpl-master/cmbc/ddy/test.cer'
@pri = OpenSSL::PKey::RSA.new(File.read(@pri_path))
@cer = OpenSSL::X509::Certificate.new(File.read(@cer_path))
@pub = @cer.public_key
@mid = '18315027819'

def sign doc, key
  str = (doc.stringify_keys.reject {|k, v| v.blank? }.sort.map {|arr| arr.join('=') }.join('&') + '&key=' + key).upcase
  sign = @pri.sign('md5', str.force_encoding("utf-8"))
  # signature = sign.unpack('H*').first
  # return signature
  Base64::strict_encode64(sign)
end

MAX_ENCRYPT_LENGTH = 245
MAX_DECRYPT_LENGTH = 256
def encrypt message
  bytes_array = message.unpack("C*")
  input_length = bytes_array.length

  encryt_str, offset, i = "", 0, 0
  begin
    encryt_bytes = bytes_array[offset, MAX_ENCRYPT_LENGTH]
    encryt_str << @pub.public_encrypt(encryt_bytes.pack("C*")) # 加密
    offset = (i += 1) * MAX_ENCRYPT_LENGTH
  end while input_length - offset > 0

  Base64::strict_encode64(encryt_str)
end

def verify sign, body, key
  body = JSON.parse(Base64::decode64(body))
  str = (body.stringify_keys.reject {|k, v| v.blank? }.sort.map {|arr| arr.join('=') }.join('&') + '&key=' + key).upcase
  @pub.verify('md5', Base64::decode64(sign), str)
end

def decrypt message
  bytes_array = Base64::decode64(message)
  input_length = bytes_array.length

  decryt_str, offset, i = "", 0, 0
  begin
    decryt_bytes = bytes_array[offset, MAX_DECRYPT_LENGTH]
    decryt_str << @pri.private_decrypt(decryt_bytes) # 解密
    offset = (i += 1) * MAX_DECRYPT_LENGTH
  end while input_length - offset > 0

  decryt_str
end

def single_apply
  doc = {
    version: '1.0',
    merchant_id: @mid,
    agent_merchant_id: '10405957629',
    merchant_trans_id: SecureRandom.hex(12),
  }
  content = {
    body: {
      trade_no: SecureRandom.hex(12),
      drawee_acc_no: "6226223303332061",
      drawee_acc_name: "测试用",
      # drawee_party_id: "305100000013",
      drawee_phone_num: "13867937532",
      drawee_cert_type: "1",
      drawee_cert_no: "371200196611047290",
      start_date: "20200701",
      end_date: "20211009",
      # limit_amt: "1234",
      postscript: '签约',
      acct_type: '1',
      extend_data: '',
    }
  }
  puts content
  content[:sign] = sign(content[:body], doc[:merchant_trans_id])
  content[:body] = Base64::strict_encode64(content[:body].to_json)
  # doc[:business_content] = Base64.urlsafe_encode64(@pub.public_encrypt(content.to_json))
  doc[:business_content] = encrypt(content.to_json)
  url = @url + '/api/white/single_sign'
  resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
  puts resp
  r = JSON.parse(resp.body).deep_symbolize_keys
  content = decrypt(r[:business_content])
  content = JSON.parse(content).deep_symbolize_keys
  verify(content[:sign], content[:body], r[:merchant_trans_id])
  puts Base64::strict_decode64(content[:body])
end

# single_apply

# protocol_id: 2020070100844984
def single_sms_confirm
  doc = {
    version: '1.0',
    merchant_id: @mid,
    agent_merchant_id: '10405957629',
    merchant_trans_id: SecureRandom.hex(12),
  }
  content = {
    body: {
      trade_no: '68e26b9e108c8e28cd418977',
      phone_code: '415548',
    }
  }
  puts content
  content[:sign] = sign(content[:body], doc[:merchant_trans_id])
  content[:body] = Base64::strict_encode64(content[:body].to_json)
  # doc[:business_content] = Base64.urlsafe_encode64(@pub.public_encrypt(content.to_json))
  doc[:business_content] = encrypt(content.to_json)
  url = @url + '/api/white/single_sms_confirm'
  resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
  r = JSON.parse(resp.body).deep_symbolize_keys
  content = decrypt(r[:business_content])
  content = JSON.parse(content).deep_symbolize_keys
  verify(content[:sign], content[:body], r[:merchant_trans_id])
  puts Base64::strict_decode64(content[:body])
end

# single_sms_confirm

def pay
  doc = {
    version: '1.0',
    merchant_id: @mid,
    agent_merchant_id: '10405957629',
    merchant_trans_id: SecureRandom.hex(12),
  }
  content = {
    body: {
      post_script: '测试',
      summary: 'summ',
      trade_no: SecureRandom.hex(12),
      currency_code: 'CNY',
      amount: '9.00',
      protocol_id: '2020070100845040',
      notify_url: 'https://api-dev.pooul.com/v2/notifies/ns/pay_order/ddy/123456',
      bank_code: 'CMBC',
    }
  }
  puts doc
  puts content
  content[:sign] = sign(content[:body], doc[:merchant_trans_id])
  content[:body] = Base64::strict_encode64(content[:body].to_json)
  # doc[:business_content] = Base64.urlsafe_encode64(@pub.public_encrypt(content.to_json))
  doc[:business_content] = encrypt(content.to_json)
  url = @url + '/api/trans/single_collect'
  resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
  r = JSON.parse(resp.body).deep_symbolize_keys
  content = decrypt(r[:business_content])
  content = JSON.parse(content).deep_symbolize_keys
  verify(content[:sign], content[:body], r[:merchant_trans_id])
  puts Base64::strict_decode64(content[:body])
end

# pay

# 4c752911d50d4103c6c90d3b
# {
#   "amount":"9.00",
#   "business_msg":"交易处理成功",
#   "business_code":"E_0000",
#   "business_status":"1",
#   "trade_no":"4c752911d50d4103c6c90d3b",
#   "trans_id":"1871587167",
#   "name":"",
#   "acct":"",
#   "party_id":"",
#   "cert_type":"",
#   "cert_no":"",
#   "mobile":""
# }
def query
  doc = {
    version: '1.0',
    merchant_id: @mid,
    agent_merchant_id: '10405957629',
    merchant_trans_id: SecureRandom.hex(12),
  }
  content = {
    body: {
      org_trade_no: 'f34b1f91c6551f6b230f7068',
    }
  }
  puts doc
  puts content
  content[:sign] = sign(content[:body], doc[:merchant_trans_id])
  content[:body] = Base64::strict_encode64(content[:body].to_json)
  # doc[:business_content] = Base64.urlsafe_encode64(@pub.public_encrypt(content.to_json))
  doc[:business_content] = encrypt(content.to_json)
  url = @url + '/api/trans/single_query'
  resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
  r = JSON.parse(resp.body).deep_symbolize_keys
  content = decrypt(r[:business_content])
  content = JSON.parse(content).deep_symbolize_keys
  verify(content[:sign], content[:body], r[:merchant_trans_id])
  puts Base64::strict_decode64(content[:body])
end

# query

# {
#   "business_msg":"该交易日无账单",
#   "business_code":"E_3003",
#   "business_status":"1"
# }
# {
#   "business_msg":"处理成功",
#   "business_code":"E_0000",
#   "business_status":"1",
#   "bill_data":"20200713|0.00|0|0.00|0|0.00",
#   "totle_num":0
# }
# {
#   "business_msg":"处理成功",
#   "business_code":"E_0000",
#   "business_status":"1",
#   "bill_data":"
#   20200714|27.00|4|0.00|0|0.00
#   18315027819||2001|996ec7dce8ab5707ead577a8|1871587164|||CNY|5.00|0.50|1
#   18315027819||2001|f34b1f91c6551f6b230f7068|1871587165|||CNY|5.00|0.50|1
#   18315027819||2001|0daf0bb2159324c5f79a5e9f|1871587166|||CNY|8.00|0.50|1
#   18315027819||2001|4c752911d50d4103c6c90d3b|1871587167|||CNY|9.00|0.50|1",
#   "totle_num":4
# }
def download_bill
  doc = {
    version: '1.0',
    merchant_id: @mid,
    agent_merchant_id: '10405957629',
    merchant_trans_id: SecureRandom.hex(12),
  }
  content = {
    body: {
      trans_date: '20200714',
      business_type: '1',
      bill_type: '1',
      page_no: 50,
      page_size: 100,
    }
  }
  puts doc
  puts content
  content[:sign] = sign(content[:body], doc[:merchant_trans_id])
  content[:body] = Base64::strict_encode64(content[:body].to_json)
  # doc[:business_content] = Base64.urlsafe_encode64(@pub.public_encrypt(content.to_json))
  doc[:business_content] = encrypt(content.to_json)
  url = @url + '/api/bill'
  resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
  r = JSON.parse(resp.body).deep_symbolize_keys
  content = decrypt(r[:business_content])
  content = JSON.parse(content).deep_symbolize_keys
  verify(content[:sign], content[:body], r[:merchant_trans_id])
  puts Base64::strict_decode64(content[:body])
  s = JSON.parse(Base64::strict_decode64(content[:body])).deep_symbolize_keys
  s = s[:bill_data].split('\n')
  puts s
end

# download_bill

# ruby code_snippets/test_ddy.rb
