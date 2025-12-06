# frozen_string_literal: true

module Ns
  class AppConfig
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:AppConfig) }
    field :subject, type: Integer # 11: 美宝易, 12: 租赁e缴款, 13: 分销易, 21: 苏宁
    field :use_for, type: Integer # 1: wx_minipg, 2: wx_mp, 3: wx_web, 11: verify_code, 12: account_open 13: bill_remind
    # appid部分
    field :appid, type: String
    field :secret, type: String
    # 短信部分
    field :sign_name, type: String # 签名
    field :template_id, type: String # 模板id

    def self.get_config subject, use_for
      config = where(subject: subject, use_for: use_for).first
      return nil if config.blank?
      config.slice(:appid, :secret, :sign_name, :template_id)
    end

  end
end

