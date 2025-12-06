#frozen_string_literal: true

module Ns
  class PreOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    include OrderNotifyable

    field :mch_pre_id, type: String
    field :notify_url, type: String

    # field :time_start, type: Time
    field :time_expire, type: Time # 预下单过期时间

    field :total_fee, type: Integer # 分

    field :body, type: String
    field :attach, type: String
    field :spbill_create_ip, type: String
    field :device_info, type: String
    field :op_user_id, type: String

    field :pre_state, type: Integer, default: -1 # 预支付状态 -1: 初始化(未支付), 0: 支付成功, 3: 已关闭, 6: 支付中
    field :succ_at, type: Time # 支付成功的时间

    before_create do |s|
      s[:level_code] = s.merchant.level_code
    end

    after_update do |s|
      if pre_state_changed? && pre_state == 0  # 0 交易成功需要发送通知给下游
        s.pre_order_notified
        if body == 'sms_recharge' # 短信购买
          sr = SmsRecharge.find(self[:attach])
          sr.update!(status: 0) if total_fee == sr.total_fee
        end
      end
    end

    validates_format_of :notify_url, :with => HttpUrlRegexp, allow_nil: true
    validates_presence_of  :mch_pre_id, :merchant_id
    validates_numericality_of :total_fee, only_integer: true

    has_many :pay_orders

    belongs_to :merchant

    index({merchant_id: 1, mch_pre_id: 1}, unique: true)

    as_json_filter methods: %i[merchant_info pre_msg]

    def merchant_info
      merchant.basic_info
    end

    def pre_msg
      # 苏宁，预下单需要按照苏宁的前端url返回
      if merchant.platform_merchant[:subject].to_i == 21
        {
          pay_url: "#{ MyEnv.config[:snbm_domain_url] }/pre_order?merchant_id=#{ merchant_id }&pre_order_id=#{ id }"
        }
      else
        {
          pay_url: "#{ MyEnv.config[:mch_domain_url] }/pre_order?merchant_id=#{ merchant_id }&pre_order_id=#{ id }"
        }
      end
    end

    # 去支付的时候需要不同的mch_trade_id，每次生成不一样的
    def mch_trade_id_for_pay
      mch_pre_id + '.' + (pay_orders.count + 1).to_s
    end

    def cannot_pay?
      # (time_expire < Time.current) || pay_order_success?
      pre_state.in?([0, 3]) # 已关闭，支付成功 都不让再支付了
    end

    # def pay_order_success?
    #   # 一定要有支付成功的pay_order才行，如果是成功后转入退款，这条预付单也可以重新支付
    #   pay_orders.map{ |po| po.trade_state }.include?(0)
    # end

  end
end

