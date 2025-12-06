# frozen_string_literal: true

module Ns
  class SmsRecharge
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:SmsRecharge) }
    field :status, type: Integer, default: -1 # -1/0/1, 初始化/成功/取消
    field :name, type: String # 套餐名
    field :sms_count, type: Integer # 短信数量
    field :pack_fee, type: Integer # 费用
    field :count, type: Integer # 购买数量
    field :total_fee, type: Integer # 订单总金额
    field :transfer_memo, type: String # 转账备注，六位随机数，带英文，保证不能重复
    field :user_id, type: Integer # 操作员

    belongs_to :sms_pack
    belongs_to :platform_merchant

    before_create do |s|
      s[:name] = sms_pack.name
      s[:sms_count] = sms_pack.sms_count
      s[:pack_fee] = sms_pack.pack_fee
      s[:total_fee] = sms_pack.pack_fee * count
      s[:transfer_memo] = SmsRecharge.get_rand
    end

    after_update do |s|
      if s.status_changed? && status == 0
        mc = MerchantConfig.find_by(merchant_id: platform_merchant_id)
        mc.update(sms_count: (mc[:sms_count].to_i + sms_count * count))
      end
    end

    def self.get_rand
      r = SecureRandom.hex(3)
      if self.where(transfer_memo: r).present?
        self.get_rand
      else
        return r
      end
    end

  end
end
