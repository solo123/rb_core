# frozen_string_literal: true

module Ns
  class SmsTemplate
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:SmsTemplate) }
    field :channel_type, type: Integer # 1 鸿联九五 2 阿里云
    field :aliyun_template_code, type: String # 阿里云的短信模板
    field :sms_type, type: Integer # 1: 入驻商户开通，2: 账单通知（包括逾期前，逾期，逾期后）
    field :sign_name, type: String # 签名
    field :content, type: String # 内容，内容要特别注意，沟通好最多放出来哪几个可选参数后，设置内容时，必须要按照要求来给可选参数其中某几个
    field :send_date, type: Array # 发送日期，只有sms_type: 2才有
    field :send_time, type: Array # 发送时间点，只有sms_type: 2才有

    belongs_to :platform_merchant

  end
end
