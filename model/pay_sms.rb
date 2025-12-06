#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

# {
#   "orderDate": "20170412",
#   "orderNo": "58ee1230ffea0e7baf1a09ac",
#   "origRespCode": "XE",
#   "origRespDesc": "系统处理中",
#   "payId": "20170412060006138652",
#   "payTime": "20170412194432",
#   "refundAmt": "0",
#   "requestNo": "58ee1711ffea0e7c364ec8dc",
#   "respCode": "00",
#   "respDesc": "交易成功",
#   "transAmt": "100",
#   "transId": "04",
#   "version": "V1.0"
# },

module Ns
  class PaySms
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # field :_id, type: Integer, default: -> { AutoIncId.get_next(:PayQuery) }

    field :orig_doc, type: Hash, default: {}

    belongs_to :pay_order

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    # def PaySms.send(doc, route)
    #   txnTime_p = Time.now.strftime("%Y%m%d%H%M%S")
    #   enc_passwd = "12345678"
    #   cert_id_p = get_cert_id
    #   #enc_passwd = des_enc(txnTime_p, "12345678")
    #   {
    #       version: "1.0.0",
    #       encoding: "utf-8",
    #       merId: route.channel_mch_id, #商户编号
    #       merName: order[:merchant_name], # 商户名称
    #       merAbbr: order[:merchant_abbr], #商户简称
    #       txnTime: txnTime_p,
    #       merPwd: enc_passwd,
    #       certId: cert_id_p.to_s
    #   }
    # end

    def get_cert_id
      key_dir = APP_CONF[:key_dir]
      raw = File.read "#{key_dir}/fundshare.cer"
      certificate = OpenSSL::X509::Certificate.new raw
      serial = certificate.serial
    end
  end

end
