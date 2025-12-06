
# 商户注册
# {
#   merName: "普尔翰达联调",
#   merNo: "830010480010049",
#   orgNo: "301100144200001",
#   respCode: "0000",
#   respDesc: "商户注册成功",
#   signature: "NWihtNGIkRu+3lJyUHF6NCCF1UwSC9eki4yrViQjG8nnzOnP5D4FHCZ4BGBhJ9LmsO6s4si4Xmxga1kUU1IFBWz4AzPZn050pZ0X9imXTNlD0K27WZbqNoHp89tbqBmLwoZtXDvcUfbAuWDJZhvXmp8vN24cAgoLt7N9J2zGrU2NsuFHU9s0UZ3lVVLQHrKjWplPTzADqmwa54gMA260BlJiD2+cGRTsq1cAAQPLZ1/KfJYTIZtUOteUIXuIbsBK66FREbae/zB7jAsl1pTpwfaG3t4tmjF1NfCaIXuID0vHBt/s0yLsRgDnRLKw9NsFag2ZlqsgBV4M8UvXK5UZmg==",
#   version: "V1.1"
# }
aget '/register' do
  doc = {
    requestNo:    '1111110309005',
    version:      'V1.1',
    orgNo:        '301100144200001',
    merType:      '1',
    merName:      '普尔翰达联调',
    legalPerson:  '黄文威',
    cerdType:     '1',
    cerdId:       '440882199210020640',
    address:      '440000,440100,440104,五羊新城',
    contName:     '黄文威',
    contPhone:    '15012626161',
    contEmail:    'mr.huangwenwei@gmail.com',
    cardBank:     '1050000',
    cardBankName: '建设银行',
    cardBranch:   '48145',
    cardProv:     '440000',
    cardCity:     '440100',
    isCompay:     '1',
    cardType:     '1',
    cardNo:       Base64.strict_encode64('6227003326110234944'),
    cardPerson:   '黄文威',
    product:      '5,0,0.0035,0.0005,1,1,0,0;6,0,0.0035,0.0005,2,1,0,0;'
  }

  @js_app[:channel].post(:register, doc).notify(self)

  on_succeed do |http|
    halt_ok data: Json(http.response)
  end
end
