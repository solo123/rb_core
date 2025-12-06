#frozen_string_literal: true

module Ns
  class SysConfig
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    # 短信购买配置
    # sms_recharge: {
    #   merchant_id:
    # }

  end
end
