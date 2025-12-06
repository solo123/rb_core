require 'date'
require 'base64'
require 'httparty'
require 'rjb'
require 'active_support/all'

# UAT环境 测试
@url = 'https://111.205.207.136:55016/webgateway/dtconnect.do'
@merchant_id = '8087422838759669'
@pri_path = '/js/websites/szpl-master/cmbc/hyb_certs/99277.sm2'
@pin = '123cmbc'
@pub_path = '/js/websites/szpl-master/cmbc/hyb_certs/cmbc.cer'
@merchant_no = '99277'
@client_jks = '/js/websites/szpl-master/cmbc/hyb_certs/client2.jks'
@trust_jks = '/js/websites/szpl-master/cmbc/hyb_certs/trust2.jks'
@client_jks_pwd = '111111'
# 黑土 110113199401010909 6227009930499471841 17099304680

# BBJ测试
# @url = 'https://111.205.207.136:41414/webgateway/dtconnect.do'
# @merchant_id = '3496915629568856'

# @jar_path = Dir.glob("jars/hyb_jars/*.jar").join(':')
@jar_path = Dir.glob("cmbc/ryb_jars/*.jar").join(':')
@jar = Rjb::load(@jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])
@str = Rjb::import("java.lang.String")
@ms = Rjb::import("com.cmbc.connect.impl.DBankHttpsMessageSender")

# 客户信息检查
def cust_info_check
  message_sender = @ms.new(@pri_path, @pin, @pub_path, @url, @merchant_no, @client_jks, @trust_jks, @client_jks_pwd, @client_jks_pwd)
  code = @str.new_with_sig('Ljava.lang.String;', 'MECustInfoCheck')
  channel_jnl_no = '621692' + Time.now.strftime('%Y%m%d') + Time.now.to_datetime.strftime('%H%M%S%L') + @merchant_no + '0000'
  channel_jnl_no = @str.new_with_sig('Ljava.lang.String;', channel_jnl_no)
  hashmap = Rjb::import("java.util.HashMap").new
  data = {
    IdNo: '110113199401010909',
    TransType: '00',
    CifName: '黑土'
  }
  data.each_pair{ |k, v| hashmap.put(@str.new_with_sig('Ljava.lang.String;', k.to_s), @str.new_with_sig('Ljava.lang.String;', v.to_s)) }
  result = message_sender.sendMessage(code, hashmap, channel_jnl_no).toString
  puts result
  result[1...-1].split(', ').map{ |a| a.split('=') }.to_h
end

# cust_info_check

def req code, data
  channel_jnl_no = '621692' + Time.current.strftime('%Y%m%d%H%M%S%L') + @merchant_no.to_s + '0000'
  puts channel_jnl_no
  doc = {
    env: 'development',
    merchant_id: @merchant_id,
    channel_jnl_no: channel_jnl_no,
    url: @url,
    pem_pfx_pin: @pin,
    merchant_no: @merchant_no,
    client_jks_pwd: @client_jks_pwd,
    code: code,
    data_map: data
  }
  # 发起请求
  puts doc.to_json
  result = HTTParty.post(@java_url, body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
  puts result
  result[1...-1].split(', ').map{ |a| a.split('=') }.to_h.symbolize_keys
end

# {
#   EAcNo: '6216923600083802',
#   EProtocolAcNo: '191070031000048740',
#   ChannelJnlNo: '62169220190731165911360992770000',
# }
# 三类户开户
def open3
  data = {
    CifName: '张天志',
    IdNo: '110113191008298399',
    MobilePhone: '13161774772',
    TAcNo: '4129639235599523',
    SignPay: 'Y', # 是否开通支付缴费
    # AgreeSetPayFlagUnBinding: 'Y', # 是否签约非绑入金
  }
  puts req('MEIIIAccountOpen', data)
end

# open3

def account_query
  data = {
    EProtocolAcNo: '191070022000048456',
  }
  puts req('MEAccountQuery', data)
end

# account_query

def get_token
  data = {
    EProtocolAcNo: '191070022000048456',
  }
  req('METokenGenerate', data)
end

def tran
  data = {
    Amount: '100.00',
    EProtocolAcNo: '191070022000048456',
    Remark: '直销银行转账',
    Token: get_token[:Token],
    SignPay: 'Y', # 是否开通支付缴费
  }
  puts req('MELEBankInnnerTransfer', data)
end

# tran


