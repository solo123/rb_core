#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

# {
#   "codeUrl": "weixin://wxpay/bizpayurl?pr=m8nUcoc",
#   "nofityUrl": "http://gateway-test.pooulcloud.cn/pay_notifies/dianzi/-5",
#   "orderDate": "20170412",
#   "orderNo": "58edda90ffea0e787f3a5ab6",
#   "productId": "0104",
#   "requestNo": "58edda90ffea0e787f3a5ab6",
#   "respCode": "00",
#   "respDesc": "交易成功",
#   "subMerNo": "923010480010001",
#   "transAmt": "100",
#   "transId": "10",
#   "version": "V1.0"
# },

# 应答码
# 描述
#
# 00
# 成功
#
# 30
# 格式错误
# 解析报文失败
# 40
# 请求的功能尚不支持
#
# 91
# 渠道方无法连接
#
# 96
# 交易拒绝
# 系统内部错误
# 98
# 接收渠道应答结果超时
#
# A0
# 报文校验失败
#
# X1
# 查询结果为空
# 渠道方应答中，结果信息为空
# XE
# 交易结果未知

module Ns
  class PayResponse
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # field :_id, type: Integer, default: -> { AutoIncId.get_next(:PayResponse) }

    field :orig_doc, type: Hash, default: {}

    belongs_to :pay_order, index: true
    # belongs_to :pay_route

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    # def succeed?
    #   respCode == '00' #&& self[:respDesc] == '交易成功'
    # end
    #
    # def fail?
    #   respCode && respCode != '00'
    # end
    #
    # def state
    #   if succeed?
    #     'success'
    #   elsif fail?
    #     "pay_fail_#{respCode}"
    #   elsif self[:debug].present?
    #     'http_error'
    #   else
    #     'error'
    #   end
    # end

  end
end
