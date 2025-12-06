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
@mch_no = '0300000700000015'
@account_name = '深圳市普尔瀚达科技有限公司'
@account_no = '610125803'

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
@cer = '/js/websites/szpl-master/cmbc/certs/bankcertsm2.cer'
@sm2_pwd = '123123'
@pfx = '/js/websites/szpl-master/cmbc/certs/RSA_2048.pfx'
@pfx_pwd = '123456'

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

  doc = { merchant_id: '6044885632395970', key_pass: '123123', body: body.to_json }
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

  doc = { merchant_id: '6044885632395970', key_pass: '123123', body: body }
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

# 测试签约
def test001
  now = Time.now
  data = {
    clientType: '0',
    clientId: '000024',
    clientName: '测试',
    idType: '0',
    idCode: '100000199808039192',
    actorName: '测试',
    actorIdCode: '100000299808039192',
    mobile: '',
    # bankAcc: '898931893821973271',
    # bankNo: '832183821381221',
    # openBranchNo: '8321838213812'
  }
  params = {
    transCode: 'SCS_T000006', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  # jar_path = Dir.glob("cmbc/jars/*.jar").join(':')
  # jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  # jc = Rjb::import("cfca.util.cipher.lib.JCrypto")

  # jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  # session = jc.getInstance.openSession(jc.JSOFT_LIB)

  # str = Rjb::import('java.lang.String')
  # xc = Rjb::import("cfca.x509.certificate.X509Cert")
  # envelope_util = Rjb::import("cfca.util.EnvelopeUtil")
  # mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")

  # su = Rjb::import("cfca.util.SignatureUtil2")
  # ku = Rjb::import("cfca.util.KeyUtil")

  # cert = File.read(File.expand_path("../../cmbc/certs/bankcertsm2.cer", __FILE__))
  # xc_instance = xc.new(cert)

  # data_bytes = str.new_with_sig('Ljava.lang.String;', params[:body].to_json).getBytes("UTF8")
  # body_context = envelope_util.envelopeMessage(data_bytes, mechanism.SM4_CBC, [xc_instance], session)

  # sm2_path = str.new_with_sig('Ljava.lang.String;', "/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/corp.sm2")
  # sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  # sm2Pass = str.new_with_sig('Ljava.lang.String;', '123123')
  # custPrivateKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)

  # sign_util = su.new
  # sign_util.setSm2WithZFlag(true);
  # sign_bytes = str.new_with_sig('Ljava.lang.String;', params[:body].to_json).getBytes("UTF8")
  # sgntr = sign_util.p1SignMessage(mechanism.SM3_SM2, sign_bytes, custPrivateKey, session)

  # params[:body] = body_context
  # params[:sgntr] = sgntr
  puts params

  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts params
  # response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  # response = HTTParty.post(@url, body: params, p12: File.read(@pfx), p12_password: @pfx_pwd, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  response = HTTParty.post(@url, body: params, verify: true, p12: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/RSA_2048.pfx'), p12_password: '123456', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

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

# test001

# 测试余额变动通知
def test002
  params = {
    # "body" => "MIIC2AYKKoEcz1UGAQQCA6CCAsgwggLEAgECMYGdMIGaAgECgBQ0Kx7KpTN0MmPCPw6aJ0eJ4A8cyTANBgkqgRzPVQGCLQMFAARw0iwHAnb4CnsIcopgOa9flb4XKEt4IjlBvCT9JCMj+6v9/lvS3QST1m9xqyfxhDa9Ec416v2JiIfMXulnvmn9DWxzQfAUdwn7R3PAQAAbWL+KNEmHMQOUtk44XrXw7fDu68oHyZSMxh/VBE4z/g6/LDCCAh0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQmT5GyNjPpLCKAk7kwbb/04CCAfDaWdn5d9iuNXmQSpdP4IvroXGV8yUdDwINIGkTDwMDvGmfxA544LFwRIP4KSiNaHcqYwCNGrERG0xmTbKziqg3J4UyyV9/Rj2SwuSuFwtMNEGiLo9FjkSMrOcTAAktztyAtmeVrppcrTsazm1ZZMEwg6722EosbwnlIsUgqnGdipNKkInEzTUxiyadOrAYDcxFbjMksu6gr2PHzEcKaF0r60v86l9A43UXekpDa32zy5tiL0IpGnhdV2y2YzGBgiEQIR0QJz5MaNUp6Q7LGkg5ywKHVjdiurLCWVJ8hmZrhnJwlUkaigDRjOO41wXSNcqZm8eCsl8mDqjMW04+WpUnS8Brnfit2MwbWpjjMXCHAJIxIO5tGbQDTdz5l04c9uSUR8bZxpVS2kZ4HFABv+2sjI3Pn1z4IPN5zeG85RE3mOcOD7QDuMOAgNg13MsaN6Tr+dxikN8hxh36Pyr8FrAtJ/EOCHlZBi0eaBzVJsFgdErA3QId6/af+iMPK8pgTMmk2EJEu44tBALLKp357G44aIhZ+6od+Kw9A1PSjgY5QgZbmKezmE6eTcdU5LlqgHfFkb/6QNGrZVeNDoGhAGocpUwWyBkOT/gCMKhNKvsk8Il0/hWWa4FDtrLPe2q3pevBFJxPI7X/K1lltXZhn3TO",
    # "sgntr" => "MEYCIQDLileZRV6ulZN354JbJY2i//q87hyGIAQVq0HwebIavQIhAP1MbvA1lAVPGS9haXfLvFGdu1NCH/bjW63QO9cHVdn7",
    # 'body' => 'MIIDuAYKKoEcz1UGAQQCA6CCA6gwggOkAgECMYGdMIGaAgECgBTVK4mmLEgTNsRD96Pkf5+7qAbdvjANBgkqgRzPVQGCLQMFAARwt7zlCaahsiMs/tOmmg6bi/o4jipe1I5AB65GLsFKmVGrNJS4sp0h/mZFDqukwxDLSd+ycpAaqDEW9RoHa+IRtx2/Er3+yqotjRYCmDxlksKj1lD7I4VKloEuDWEHmuveIfmoX414Cxl3XH7QvfYM9jCCAv0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQjB/fNdIc/odzsYB0MwyqX4CCAtARTrBah7NxsHV0BS1FOOdsdp6hZOwJ5rPYiOphGuKHL8lxfgG5cpHKMiUDRYKBiXiqqrV8hwMcXD0RIUFG8wsZX0+jH4Bevtq8kbXrabYaCHZnac9R+c0uLOM5gFDyn0PQb3fYmRCAmgHAA1Bu73arq4E262LuRvsFXu05QRxeX2YAVzPiCezlZXip9+KB03r9u730NtEx0qS1vcWZeVNN+o5SNvq88YEHa+RAy9684tJfVf0NnbpD1x1BYWO8662yiZB4zJEW7AMs29ggWGXD0JaMrsjuxS9WQyJ8QRJYWKR7o2ttTPsgsrW/GVzkMGueHj0AWXeSRu+uchpve7yMUr/5nK+hgJglIk0mrHZxur4vQvODawugkLaVmxWwlwKTJ6XrnVkuIcwIsTeu8y/rbYfJTp8mjeO6zvyzr5lNjIWyIdiT55Z/gTkJFlKuzREDJs6KvMZOIKB5I7OQ3umDL0MyZzpgbm4cL+wTXHSL9qFng7tPqJtT6kud4xjnjy0anocOFJ6ygZsSzaA9w8o3Tkky63aEK546Y3OAEzWNvDyz6luu6Wz7o2CNdzEAVJGLrwIBjRkFt9EeaLxj8iusTrjycmHYIiACu22jtZBPI31U2EFz4iD5yCxN8mdvPuX9BD5JdzEemI+fA4rNo8AIk/S6Bz39vQVEd6K3OMuri4b7SWlWVAmNB/uJrhjF5UepfKne579vy64Qc9gFJ3Evj+IyUrT3AAHEasu4sAsxpqivkaBYcEMo94OQgg8esRNWcN6K9KsC5rxj1vgcgV4FzRCtx6yCsqN/2+csNKF8/W27camI3UcwahdxKDxdM2AYdpcUvqmNdBlC6kop7vbpdLlExreXUKB7xqT6oDIAzpQ043AyvM75tZ7IVvuVzZWqpQImeFupIMqv0o0rUCiX18A/VYTDJVp+o1elJgnXLj8AhLZyNNFNXMWZGcsY2wQ=',
    # 'sgntr' => 'MEQCIBo+JUFNs3xPC0Mogn6KX8eDt61yKeDa3ylxhU2SLbl4AiArGK8Ybpix9hKsbzF+CiBwxUrwh+L/oUT2snC4wpxsDg==',
    'body' => 'MIIDeAYKKoEcz1UGAQQCA6CCA2gwggNkAgECMYGdMIGaAgECgBTVK4mmLEgTNsRD96Pkf5+7qAbdvjANBgkqgRzPVQGCLQMFAARwB9e2sofu+hdnyAX9/A9hfCfvvYBQkLdo34OHEP/6y0L7fzR58T1Lp97wXnHGY/QNu99iSvQjJysiLima9rH581KH1t3kj2ld4ZsrZI2v27CS3g/Q7ZkmzcfbH0EgW4xC++Ryzsl+MULJK0K9mTIMGTCCAr0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQbs+zSng1R/D/Lb3sj0a1LICCApAyyWxt7Qjre5dU9d7x3EmqF7R3h48SCf392UmvWFtTuFkOnY+pg1PL05GdXZwT2YxGX0FBTfMWQoKXYnyoL3Z7ETgL3TVAzdpQRx4BzXa1iPuiBpFituw+g5KzsyKDT+lM+DfO2wpvOfmexIrdmgWyk75VfYBArGTcUlMwfR6sW0S/kPC3SV3pRY4GyZHoQRH3GCMjdJ18tJztZdReEGiNY03ryG4tz0KT16OLK8TifL4MeU7zt6/GALG4J8UrB5pYmqkRjNxoCRFPhPi8EmmHHAdoZEQ3mkKy8spI6IRrjmEq33YRrZDmfREOPehc2D6fJ3k9DRtXo/mlc6AOg0W9byX4L0BVgtKMPbQH9tP0MYZinIzuJsmNMCis43zd/oITvmIgG72EzCerPoNcpM1ZFXCF+hDGiiMtpRMT01z9W2w4ATzCAeG8HvE3nWlW/JkMGHSH8VghBTq8brUJG1ZmNWM3LoWZFY51odjE+oEC55+1FHskN37ssT2eicoK++lfc6FgxDTleMX5zMKSM/zxxqrLip/HWKHt3/iC+F95sLbFms8f/TcyshKhkZ8c857jYN7zUpqDUiQtRGTBefr947Ch7YakA9C2kqqitJYLtelYrMSM7Zs3vs+4WvvotUv96cgMlmO8SHQ2vV9TmtzwAzVviMjxdN9X+iDXBQM/eYeRusQiXcsQXmfB48jFNhSVKoUkZX9ysQxlyv4cDe4EOIfZNNtQKeDucrofPoL1uxtqql6Y4syz2S2wFGZzkvT6kYDK/9GE9YdlCAUxkcfUZIaYg90iyM8/aLY5Hmd8NhTVWWJuGX4OIVz3niWcGwYnVzaV29zkm6j2Oo/9fOF5nfr2ywTd+tL0PCh7OXSfEg==',
    'sgntr' => 'MEYCIQCcympuiHzsj1V0BBTQjOQMj1R7dGPO6YsNVVZsCIgkiwIhAOqy36dgj2NCWzXX5LGfgnGhtu6zaBrTkw6YzUucvYLs',
    # 'body' => 'MIIDSAYKKoEcz1UGAQQCA6CCAzgwggM0AgECMYGdMIGaAgECgBTVK4mmLEgTNsRD96Pkf5+7qAbdvjANBgkqgRzPVQGCLQMFAARwXANgRpwcDPfsPirpU9FoQ5R6ZE4x7Iu8HnXw+T4f1doFtl9QdA/YhvgrTugXaoSaWv4P97iAqw9T1hlBoUA2vl16W5QJHTV8loqkqcBrEDaKnbjUZLQPyUiDdt2BS6lXPgkHEsmIBPOf8Q0cm1uPbDCCAo0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQrK1+JqL4GP5YtjQrKufVgoCCAmC5aQ1u4uYH7AsUEuoq+TTPfTT0cTTmxjzvKfwzMnRnGh5h+ur7PCB2FbOBJFGdgmaaAsU3MGmhIuBTJ5ZsFT+sgGSMqRFgFvKlU3t2nW3t/egThrpEhodjV5L+ODt958LEZImrJieQaxTCPFxqcwHy0oe5IkpEndv2p/36zbw2nIaQuAtAEwBmqoIT4eA7JIGb2yk+esYFmm/XksyTnx7JJefweTu6Q1RzCK0kUXBjebMpAhf0y9iiVpKi2Rd6+oD2UGekR8cmQKCGjlDchiijY980ekWhRTCsQB2muNSKSdB3lAO+CLMMkr8KIVs3KL8kjHOaLkeujt8JAswmtftRM8BJRlH8mfTpUvIsUppPT3XhS9wlYLu5yFsPqkqxJp7AI8k3H7CPD37JOhRlCj+rgtSpioj8wuuHAtIhKtvLOF4UskOWUtY27qZVd0Q218RnoMjWI9VgS7xIIRs6QUv1DVHkdZ2WhlW70OBvVfslwinDlCdUOR5+DXKgOaITMWtf1syf/BK1ww02Gg+JpsMmvzrF/SOfxX2rkwW0ewCT9ajq+BE8qX1jl8aQD1E+OYwnmW1CjaBnfcAqmooXSyKylaR7yb8+LxKDCZjju021SfdnsB9pXTyl4p3JaDnoK6SULQw9bnePwZdbUkNsMM4/KRce4cEvxuF5ugsmUgMr1pFG/sYQUbqY3yx1tRGRPfe/t/8GFoJzV0a7jWhMfZg1zkM2DjlmZAfFI0LUr6WQsPQBfCE+ioniSCMPEC99TDNwny5/2UZ8XG2K5tnQuq/EaKY6TtYSMzQaSv/uDH80zQ==',
    # 'sgntr' => 'MEQCIAHNAf8W9TWAd8w9r/m7cXtCDwaTnXHqz3D/ho6sTSm7AiApSxQ/2FBUt7GusMjmNXDpqQ0g7rDv7gyf9HZ/jweiqQ==',
    # 'body' => 'MIIDWAYKKoEcz1UGAQQCA6CCA0gwggNEAgECMYGdMIGaAgECgBTVK4mmLEgTNsRD96Pkf5+7qAbdvjANBgkqgRzPVQGCLQMFAARwMXgSsiy+YQf4pjisMORipBFImpy7l5mca7X8TLHOyJ1DrJ6hA/2WXofl2obwZA35aKVPPqJQTKldouz2ERI5H+8Ty+l7ZdSfJTQAJ5rVSRE/EkjW4+uUxLy1myxrGAb5U+mA3qViHR4EZyeDHvlb5TCCAp0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQhn4LVk12hua0B0POISbaDICCAnCQhD6HhV79+btH9/QW/ry4I9P6itMEr4sOh/0s8NPgI87ungdzmLyt9iqkalVQGsNywjTcr++ImLu+0+TIP1FRWgDYIo0EhIo25HOsATIT9ir7h0P7UZzEXcnJbzc9FA8DABzAE/zgnTfDyq34IarNbTUsxNENagKwJmJBV960hW5bYdn1LO81txkh2C+VfOwyJisj3w5MEo1cTlzu4KiEfoadr45ooztfMS5c0SZWboLjR2/kWvFjnzgCdT+qY+5wzb9QBeuSrUE9iA0D0MjgUWX9Euo7x1w18envVmrp0o8LbzuNyY3Va772WVBqlkaMsRxPr+7IvonWdRZIVPtVB8SVDojP2zN6WHkCOqQESHcnnXGZD9Fi6FTDW9jOwntsWgzWlde1DxIjpD7ASK9diEaFRhYfHAOE94Xx6MdoN7JCys8jE4R6GuXi2W+f1R8698tr+24MVEpGW888lB54gF12PSauLPAIxGNKweuFmBW5HGDEplLa4ZWZYm7baLKYTP5bBARnTOToj0++iMSnmtAHIEREg0MHCl6vGM3YE6BYWrnRD53YVsSPildb5jndx2FjlwAaaf6VCLCp9g4cIN897GMvMASiTM8rwlAl3IZqVHhUNRbh7cl9KdSt1onSY4XQcOxW1kSkqgUb2fu/53KnvNO36Cnb+a/dbslyUyjEQSqKRGntSfF3Mwaza3ymxD6ew+Hk7Uh4mQX2ldqD3tu9FigENod3YodHv6Mruy7T1icXORPFa08ttfVVA8ZZ5t4oO+oDsA7gc1m2L1BBJ8KEIxvolOM235qHX6vO9qfq0xCMysMd5wQiTPjPlpI=',
    # 'sgntr' => 'MEUCIAkZquiFDajBtnxCLd4d/rHux/e54vWXEgGzbpF6WqvhAiEAjkf/NmJsPOtqnFs4/l2QU9WyzDKz+EVn6SvkCx22stw=',
    # "channelType" => null,
    # "remark" => null,
    # "systemCode" => "G08",
    # "reqSeq" => "31000201808060031398826544C6CF1B",
    # "charset" => "utf-8",
    # "operNo" => null,
    # "reserve2" => null,
    # "version" => "02",
    # "transDate" => "20180806",
    # "transType" => "000000",
    # "source" => null,
    # "securityType" => null,
    # "reqTime" => "20180806135352166",
    # "transTime" => "135352166",
    # "channelNumber" => null,
    # "reserve" => null,
    # "branchNo" => null,
    # "merchantNum" => "3300000600004782",
    # "transCode" => "SCS_N000001"
  }
  # body = decrypt(params['body'])
  # puts body
  # puts verify(params['sgntr'], body)
  doc = { merchant_id: '8993005652821052', key_pass: 'iGoto.1105', body: params['body'] }
  body = HTTParty.post('http://39.108.99.144:80/api/ecp/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
  puts body
  puts body.encode('utf-8','GBK')
  doc = { public_cert: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/ecp_pro/cmbc.cer'), sgntr: params['sgntr'], body: body }
  puts HTTParty.post('http://39.108.99.144:80/api/ecp/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
end

# test002

# 测试修改信息
def test003
  now = Time.now
  data = {
    clientId: '000009',
    clientName: '张四',
    idType: '1',
    idCode: '900000199808039192',
  }
  params = {
    transCode: 'SCS_T000002', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params
  response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    body = decrypt(context['body'])
    puts '解析后body'
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
end

# 测试查询信息
def test004
  now = Time.now
  data = {
    clientId: '000022',
  }
  params = {
    transCode: 'SCS_Q000005', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  puts params
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params
  # response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  # response = HTTParty.post(@url, body: params, verify: true, p12: File.read(@pfx), p12_password: @pfx_pwd, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  response = HTTParty.post(@url, body: params, verify: true, p12: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/RSA_2048.pfx'), p12_password: '123456', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    body = decrypt(context['body'])
    puts '解析后body'
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
end

# test004

# 测试资金明细查询
def test005
  now = Time.now
  data = {
    clientId: '000022', # 4383192501911997
    startDate: '20190301',
    endDate: '20190330',
  }
  params = {
    transCode: 'SCS_Q000007', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  puts params
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params
  # response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  # response = HTTParty.post(@url, body: params, verify: true, p12: File.read(@pfx), p12_password: @pfx_pwd, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  response = HTTParty.post(@url, body: params, verify: true, p12: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/RSA_2048.pfx'), p12_password: '123456', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    body = decrypt(context['body'])
    puts '解析后body'
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
end

# test005

# 测试实体账号资金明细查询
def test006
  now = Time.now
  data = {
    accountNumber: @account_no,
    dateFrom: '20180906',
    dateTo: '20180930',
    pageLines: '15',
    pageNum: '1'
  }
  params = {
    transCode: 'SCS_Q000004', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  puts params
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params

  # response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  # response = HTTParty.post(@url, body: params, verify: true, p12: File.read(@pfx), p12_password: @pfx_pwd, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  response = HTTParty.post(@url, body: params, verify: true, p12: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/RSA_2048.pfx'), p12_password: '123456', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    body = decrypt(context['body'])
    puts '解析后body'
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
  # 返回结果list中的单个条目
  # {
  #   "transSeqNo":"31000201807110031095467544C63263",
  #   "itemId":"5B4529D617495840E1008000C503B048", # 无解释
  #   "transDate":"20180711",
  #   "valueDate":"20180711", # 无解释
  #   "branchNo":"9019", # 无解释
  #   "isCredit":"X",
  #   "currency":"RMB",
  #   "amount":12345.00,
  #   "accountno":"672043601",
  #   "payAcctName":"帝王洁具",
  #   "rcvAcctNumber":"109900037631",
  #   "rcvAcctName":"电签手",
  #   "transType":"300002",
  #   "transMedium":"1103", # 无解释
  #   "itemStatus":"03", # 无解释
  #   "itemTransactionType":"04", # 无解释
  #   "postingText":"采购预付款项转入"
  # }
end

# test006

# 销户
def test007
  now = Time.now
  data = {
    fundAcc: '9902000016485260',
  }
  params = {
    transCode: 'SCS_T000007', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  puts params
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params
  # response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  # response = HTTParty.post(@url, body: params, verify: true, p12: File.read(@pfx), p12_password: @pfx_pwd, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
  response = HTTParty.post(@url, body: params, verify: true, p12: File.read('/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/RSA_2048.pfx'), p12_password: '123456', headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    if context['body']
      body = decrypt(context['body'])
      puts '解析后body'
      puts body
      puts '解析后的response'
      puts context.merge({ 'body' => JSON.parse(body) })
      puts verify(context['sgntr'], body)
    end
  else
    puts context
  end
end

# test007

# 对账文件解密
def test008
  doc = {
    key_pass: '123123',
    merchant_id: 'corp.sm2',
    file_path: '/Users/bigbing/Downloads/',
    base_name: 'abc'
  }
  # resp = HTTParty.post('http://localhost:8080/yingxuan_bank_http/api/ecp/decrypt_file', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
  # puts resp

  jar_path = Dir.glob("cmbc/jars/*.jar").join(':')
  jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

  jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
  jc.getInstance().initialize(jc.JSOFT_LIB, nil)
  session = jc.getInstance.openSession(jc.JSOFT_LIB)

  str = Rjb::import("java.lang.String")
  ku = Rjb::import("cfca.util.KeyUtil")
  su = Rjb::import("cfca.util.SignatureUtil2")
  cu = Rjb::import("cfca.util.CertUtil")
  eu = Rjb::import("cfca.util.EnvelopeUtil")

  # sm2_path = str.new_with_sig('Ljava.lang.String;', @sm2)
  # sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  # sm2Pass = str.new_with_sig('Ljava.lang.String;', @sm2_pwd)
  # priKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)

  # cert = cu.getCertFromSM2(@sm2)

  # base64Bytes = str.new_with_sig('Ljava.lang.String;', body).getBytes("UTF8")
  # decryptBytes = eu.openEvelopedMessage(base64Bytes, priKey, cert, session)

  # decryptBytes.force_encoding('UTF-8')

  en_file_path = str.new_with_sig('Ljava.lang.String;', doc[:file_path] + doc[:base_name] + '.txt')
  sign_file_path = str.new_with_sig('Ljava.lang.String;', doc[:file_path] + doc[:base_name] + '.tmp')
  out_file_path = str.new_with_sig('Ljava.lang.String;', doc[:file_path] + doc[:base_name] + '.csv')
  # pkey_path = str.new_with_sig('Ljava.lang.String;', '/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/corp.sm2')
  # key_pwd = str.new_with_sig('Ljava.lang.String;', doc[:key_pass])
  sm2_path = str.new_with_sig('Ljava.lang.String;', @sm2)
  sm2_bytes = str.new_with_sig('Ljava.lang.String;', sm2_path).getBytes("UTF8")
  sm2Pass = str.new_with_sig('Ljava.lang.String;', @sm2_pwd)

  # String encryptFilePath =filePath + "\\encrypt\\" + encryptFileName;
  # String veryfiSignFilePath = filePath + "\\veryfiSign\\"+ encryptFileName;
  # String outSourceFilePath = filePath + "\\plain\\" + encryptFileName;
  # String mhtPrivateKeyPath = certFilePath + "\\corp.sm2";

  signatureUtil2 = su.new;
  mhtPriKey = ku.getPrivateKeyFromSM2(sm2_bytes, sm2Pass)
  mhtRcvX509Cert = cu.getCertFromSM2(sm2_bytes);
  eu.openEnvelopedFile(en_file_path, sign_file_path, mhtPriKey, mhtRcvX509Cert, session);

  verifyResult = signatureUtil2.p7VerifyFileAttach(sign_file_path, out_file_path, session);
  puts "验签结果：" + verifyResult.to_s;
end

# test008

# 对账文件到达通知
def test009
  params = {
    # 测试环境
    # body: 'MIIBxwYKKoEcz1UGAQQCA6CCAbcwggGzAgECMYGdMIGaAgECgBQ0Kx7KpTN0MmPCPw6aJ0eJ4A8cyTANBgkqgRzPVQGCLQMFAARwdC5dZCt7Fv9bIFw8yCmxVWFw84y1FQLovjGLu/viClkKUeIJ+vF02BWABe3Mx0M2EjmlEamVnNwwDEtGe7g5TmdDLda4uMKQljhzSbscx1o0wYXf5z5ZruMGnZdfMLmLioqKRij/NirBzw6yVu8B4TCCAQwGCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQ0HfgivMWvyUixLdh9RZxIYCB4MslxINBtwNyiXT9D5nR982SLpB/z7uL01hj+uKOeYjmTWu0MdKGYWcThjSwH831+DkYz9G1XEn2Bu9Z9zoK90RrauKGG6IooC/dPh3lcZw/g+i+MyBC4/zcXccd8NZ8AydxojKRMRB7akEOvYheCzT5dLY1I2gJ1g/AzIHHrLJTmu4mi3N1aldtEQwtk/5chzb3U0VeB4OWvAcElIzn1hff2/NBGUOgJbcJNbDWHxiWpYL3ISoHk7BrWcjogS+RQPUTs4NJiFDrtYzJVnegzVz/yPX+1Przrf4S1l+WKgqQ',
    # sgntr: 'MEYCIQC8YISxrLIdW2Fzg2XCo0o1Y+/NdKQCDURCITG/HwEe2wIhAOnkODB8m0pr/0jg+hesnyQ3qDfztjge4icRIBZGK9V3'
    # 版本环境
    body: 'MIIBxwYKKoEcz1UGAQQCA6CCAbcwggGzAgECMYGdMIGaAgECgBQ0Kx7KpTN0MmPCPw6aJ0eJ4A8cyTANBgkqgRzPVQGCLQMFAARw9muL7sv18ws8vfBeBacHMJ0swGnZVWH3X7HASSuM326evwfUF9oR0MFSM0kM/YiNXokgwcYEL6ecIk2ZwK/2Rur46BMDXrt6NbiD8zPq7uSvJ0N+gLHv4ZgxzPpF8PeNegEdTloW/wbLGxFNmigwIzCCAQwGCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQ62r+0hJiL0oR5nOD7rQvtoCB4HDuBgN7v1rO4vBHiSO8+sdvV+S9hwsKvUpAiBk7o4s7o9KRHSCM7Demc4yMzhNBXbMgt3hERhp9V1+C9hd2hFKWKXd+hZmGVnd4VzNCRpWEm2GYLF6QXUsoQW2b/forWh/NyvU07uHaeu3yN+1c7F6NsS1w+CZz67jsGjnQ0WKnpRiXPsRxgLU//tSCatRcTEAxai6IM/Zn/DWdUd26gceUbWSzVzBIuFFg1/nMqustX4xZUxl9PnRNW52yJ2/N1u350L9LoDypvU8voPqlh7+EilDBbgAS+qMBVcE6e00r',
    sgntr: 'MEQCICAJoAZYuN714xz2Tdw806cYBkbJHBfySHYvHtGJzQKCAiBZottZajmg6Mrj2YK6r3i9sqzDYXqyuFGcJAYjwDolOQ=='
  }
  body = decrypt(params[:body])
  puts body
  puts verify(params[:sgntr], body)
end

# test009

def test010
  now = Time.now
  data = {
    draweeAccNo: '6226193300116140',
    draweeAccName: '谢飞',
    tranAmount: '0.01',
    payeeAccNo: '9902000016855470',
    payeeAccName: '深圳市普尔瀚达科技有限公司',
    # postscript: '',
    # summary: '',
    testEnv: 'UAT' # UAT/VER
  }
  params = {
    transCode: 'speremitTest', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params
  response = HTTParty.post(@url, body: params, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respCode'] == '0000'
    body = decrypt(context['body'])
    puts '解析后body'
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
end

# test010

# 测试通知地址
def test011
  now = Time.now
  data = {
    fileDate: '20190723',
    fileName: '0300000800000093_20190723.csv',
    fileToken: 'scs_merchant' + '0300000800000093_20190723.csv',
  }
  puts data
  params = {
    transCode: '73402MFTR', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: SecureRandom.hex(16), # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: @mch_no,
    productCode: '', # 需要去要下产品编码
    systemCode: '', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: '',
    body: data
  }
  params[:sgntr] = sign(params[:body])
  params[:body] = encrypt(params[:body])

  puts '上传参数'
  puts params
  @url = 'https://ecptest.cmbc.com.cn:10061/ecp/httpSecuService'
  response = HTTParty.post(@url, body: params, p12: File.read(@pfx), p12_password: @pfx_pwd, verify: false, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })

  puts '回传body'
  puts response.body
  context = JSON.parse(response.body)
  if context['respStatus'] == 'S'
    body = decrypt(context['body'])
    puts '解析后body'
    puts body
    puts '解析后的response'
    puts context.merge({ 'body' => JSON.parse(body) })
    puts verify(context['sgntr'], body)
  else
    puts context
  end
end

test011

# puts system('scp root@120.77.150.102:/home/sftpuser1/upload/20190305/01201902191736370006_20190305.txt /Users/bigbing/Downloads/abcd.txt')

# 测试读取pfx证书
# require 'openssl'
# raw = File.read '/Users/bigbing/workspace/pooul/pooul_middle/cmbc/certs/RSA_2048.pfx'
# pkcs = OpenSSL::PKCS12.new raw, "123456"
# # 证书
# puts pkcs.certificate.to_pem
# # 私钥
# puts pkcs.key.export

# doc = {
#   login_name: 'fff',
#   password: '123'
# }
# (1..100).each do |i|
#   resp = HTTParty.post('https://api-dev.pooul.com/web/user/session/login_name', body: doc.to_json)
#   puts resp.headers['authorization']
# end


