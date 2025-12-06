js_biz = {
    out_trade_no: 'a002',
    total_amount: 1.35, # 订单总金额，单位为元，精确到小数点后两位，取值范围[0.01,100000000]
    subject:  '订单标题',
    body: '天虹龙华店-食品',
    sub_merchant: {
        merchant_id: '16539295716' # 二级商户的支付宝id
    }
}

PayUrl = 'https://openapi.alipay.com/gateway.do'
AppId = '2016101502183655'
AppAuthToken = '201611BB381c6d470b204e85bfb4994a25aa6X22'

b = {
    app_id: AppId,
    method: 'alipay.trade.precreate', # 接口名称
    sign_type: 'RSA', # 商户生成签名字符串所使用的签名算法类型
    charset: 'UTF-8', # 请求使用的编码格式
    timestamp: Time.current.strftime('%F %T'),
    version: '1.0',
    notify_url:  'http://gateway-test.pooulcloud.cn/pay_notifies/aa/bb',
    app_auth_token: AppAuthToken,
    biz_content: js_biz.to_json
}

K = OpenSSL::PKey::RSA.new(<<~rsa_key)
-----BEGIN RSA PRIVATE KEY-----
MIICXQIBAAKBgQDKs8tcdYpfIdLEQoN7X3lwIxLowIhQUl3Dt2MIDIzr7m89T8sQ
Ok8UZi35FNOIX4fKTVhz4dVSzjogJqrbtK8jCFN9aYhNTQsNnPR1/C19fmggxgoA
wOlGYlWdv5i4dVuoHMPoAaaVNW7xQcdti/nEZ8hxvXFipPDroBji7q3I7QIDAQAB
AoGAJLNtDK6TgSoEmVhZqgrdV/phwBasF67yHy+jFKABG+6t4XIDGEsWamEdzc2B
h12UnoJmk4S+NSH10EBwCxup4eEEwTnG2N/1O4lGmN+8sX+kzl4DxkcBz2SIuTFX
ZpSPvpkv1Fua1uzuHxfkHMIQTpz4zEC0zOM6PsmNhn+pZdkCQQD7/+PvP1ZZP4a4
pns/rztCVbqRZ6TZNevOZiN3GsbE+ZOpB861K76P1QS2AGkLVrrtbPDUA/vjj+eg
Kb2eMyVjAkEAzeuQMHTVJlHQ4Wko5eHGkFWUyculU7MLDDsfdEZe2wG/V9oCs34b
Nv01S0mdM4Htcm5KNdITWUfF/+1rMHcRbwJAVBjmiV46w9gGbrLoaK1i+lU/yOys
v+xVwHCnn0TpVqzvkTZQzndFxhxR0Sc75xPPmBKGIEsgEaZhpzqm1Be/fwJBAKaE
CsFkeMjX+FWPOCdM/8jPq9XS/ApHCnQFi1X3YdUwAI8GGJEVNOSutV4AVULFmkGi
thf3nPXheFeQodE7N7kCQQCyMWH2tD7du+WVUwUjw7cwKnqrXHeXhIHYyR+qLyIv
67qe0FC3zeKhG2fK2R1nF/2/ezcTBg4WoarBmNB81iS+
-----END RSA PRIVATE KEY-----
rsa_key

def sign_in!(doc)
    t = Base64.strict_encode64 K.sign('sha1', doc.to_signing_str)
    doc.merge!(sign: t)
end


sign_in!(b)
# r = HTTParty.post(PayUrl, body: b), headers: {'content-type': 'application/x-www-form-urlencoded; charset=utf-8'})
