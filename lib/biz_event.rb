#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module BizEvent
    def self.send(doc, prg: APP_CONF[:biz_send]['prg'])
      @logger ||= LogStashLogger.new(
        host:                         APP_CONF[:biz_send]['host'],
        port:                         5228,
        :formatter                    => :json_lines,
        sync:                         true,
        buffer_max_items:             200,
        buffer_max_interval:          2,
        drop_messages_on_flush_error: false,
        drop_messages_on_full_buffer: false
      )
      @logger.info doc.merge(prg: prg)#.tap {|s| ap s}
    rescue
      nil
    end
  end
end


# log_js = {
#   prg: 'pgate',
#   type: 'pay',
#   step: 'request',
#   out_trade_no: js[:data][:out_trade_no],
#   remote_ip: request.remote_ip,
#   org: js[:org_code],
#   request_data: js,
#   message: "pay from #{js[:org_code]}..."
# }


# log_js = {
#   prg: 'gateway', type: 'info', status: 'pay_success', step: 'response', out_trade_no: out_trade_no,
#   data: hash_data, message: "pay from ..."
# }
# logger.info log_js

# prg发送日志项目的标记，比如网关用gateway，管理后台用admin
# status,日志相关的动作，支付用pay，查询用query,通知用notify
# 支付成功时，status = "pay_success",用于支付统计
# step，请求进行到的步骤，收到的请求用request，从上游的返回用response
# out_trade_no订单编号
# url 发送请求的目的url
# data请求/返回的json内容，需要转成hash，里面的字段才能被elasticsearch识别
# message描述
#
#
# log_js = {
#   prg: 'gateway', type: 'info', status: 'pay', step: 'request', out_trade_no: out_trade_no,  url: 'www.to.com'
# data: hash_data, message: "pay from ..."
# }
# logger.info log_js
