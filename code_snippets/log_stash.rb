gem 'logstash-logger'

require 'logstash-logger'
config.logstash.formatter = :json_lines
config.logstash.buffer_max_items = 50
config.logstash.buffer_max_interval = 5
config.logstash.drop_messages_on_flush_error = false
config.logstash.drop_messages_on_full_buffer = true
config.logstash.host = 'log.pooulcloud.cn'
config.logstash.port = 5228


# controller 里 



logger = LogStashLogger.new(
  host: 'log.pooulcloud.cn',
  port: 5228,
  :formatter => :json_lines,
  buffer_max_items: 50,
  buffer_max_interval: 5,
  drop_messages_on_flush_error: false,
  drop_messages_on_full_buffer: true
)


log_js = {
  prg: 'pgate',
  type: 'pay',
  step: 'request',
  out_trade_no: js[:data][:out_trade_no],
  remote_ip: request.remote_ip,
  org: js[:org_code],
  request_data: js,
  message: "pay from #{js[:org_code]}..."
}
logger.info log_js
