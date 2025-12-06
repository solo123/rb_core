#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :pay_type, type: String
    field :nonce_str, type: String #与merchant_id组合后，只能使用一次

    field :mch_trade_id, type: String #out_trade_no
    field :ch_trade_id, type: String #out_trade_no
    field :device_info, type: String
    field :body, type: String
    field :attach, type: String
    field :total_fee, type: Integer #分
    field :spbill_create_ip, type: String
    field :notify_url, type: String
    field :time_start, type: Integer
    field :time_expire, type: Integer
    field :op_user_id, type: String
    field :goods_tag, type: String
    field :limit_pay, type: String
    # field :order_time, type: Time
    field :trade_state, type: Integer, default: -1 #success, fail
    field :data, type: Hash
    field :settle_type, type: Integer, default: 1 #0:t0结算， 1：t1结算（默认t1）
    field :settle_tag, type: Integer
    field :settle_status, type: Integer, default: 0 #->{  pay_route.need_settle ? 1 : 0} #0: 不D0， 1：d0, 2：done
    # field :merchant_id, type: BSON::ObjectId
    BASE_CALLBACk_URL  = 'https' + MyEnv.server_name.to_s + '/web/notify/pay_callbacks/%s/%s'
    PAY_TYPE = %w[
      wechat.scan
      wechat.jsapi
      wechat.jsurl
      wechat.wap
      wechat.app
      alipay.scan
      alipay.jsapi
      alipay.wap
      alipay.app
      common.micro
    ]

    validates_format_of :notify_url, :with => HttpUrlRegexp, allow_nil: true
    validates_presence_of  :mch_trade_id#, :merchant_id
    validates_inclusion_of :pay_type, in: PAY_TYPE
    validates_numericality_of :total_fee, only_integer: true


    # validate do |s|
    #   errors[:settle_type] << '非结算时间段' if s.settle? && !s.settle_time_ok?
    # end

    belongs_to :merchant
    index({merchant_id: 1, nonce_str: 1}, unique: true) #nonce_str 限制只能使用一次
    belongs_to :pay_route, index: true

    has_one :pay_notify#, class_name: 'PayNotify'
    has_one :pay_response
    has_many :pay_queries
    has_many :refund_orders

    # index({mch_trade_id: 1, merchant_id: 1}, unique: true)
    # index created_at: -1, trade_state: 1

    # after_create do |s|
    #   s.biz_send
    # end

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    %i[pay query close sms confirm preorder payconfirm].each do |m|
      define_method m do
        pay_route.tap {|s| s.send m, self }
      end
    end

    def settle?
      self[:settle_type] == 0
    end

    def settle_time_ok?
      curr_time_in?(Settlement.Constget(self.short_class_name)::TIME_RANGE)
    end

    def curr_time_in?(s_range)
      Time.current.strftime('%H:%M').in?(s_range)
    end

    def set_status(status)
      return if status == self[:trade_state]
      update trade_state: status
      return unless status == 0 || status == 11 || status == 13
      biz_send
      push_to_settle_queue if settle? && settle_time_ok?
    end

    def biz_send
      t = self.as_document
      t.delete(:_type)
      t[:pay_order_id] = t.delete(:_id)
      t[:route_name] = self.pay_route.channel_name
      t[:route_mch_id] = self.pay_route.channel_mch_id
      BizEvent.send(Json t.to_json)
    end


    # def set_limit
    #   route_id = self.pay_route_id
    #   redis = Redis.new
    #   key = "route-#{route_id }-" + Time.current.strftime("%Y%m%d")
    #   if !redis.exists(key)
    #     #puts "key inited"
    #     redis.hset(key, "count_limit", 1)
    #     redis.hset(key, "prepay_count", 1)
    #     redis.hset(key, "daily_limit", self.total_fee)
    #     redis.expire(key, 86400)
    #   else
    #     #puts "key updated"
    #     redis.hset(key, "count_limit", redis.hget(key, "count_limit").to_i + 1)
    #     redis.hset(key, "daily_limit", redis.hget(key, "daily_limit").to_i + self.total_fee)
    #   end
    #   #puts "set key #{key} limit to daily#{redis.hget(key, "daily_limit").to_i}"
    #   #puts "set key #{key} limit to count#{redis.hget(key, "count_limit").to_i}"
    #   #success_rate = redis.hget(key, "count_limit").to_i.to_f / redis.hget(key, "prepay_count").to_i.to_f
    #   #puts "success rate is #{success_rate} "
    # end

    def self.biz_send_all
      where(status: 'success').each {|e| e.biz_send }
    end

    def push_to_settle_queue
      Settlement.queue_add(self)
    end

    def url_for(act)
      url = self.class.Constget(:TargetUrl)
      url.is_a?(String) ? url : url[act.to_sym]
    end

    def gw_notify_url
      format(BASE_NOTIFY_URL, short_class_name, self[:pay_route_id])
    end

    def gw_notify_url_get
      format(BASE_CALLBACK_URL, short_class_name, self[:pay_route_id], self[:id])
    end

    def gw_callback_url
      format(BASE_CALLBACk_URL, short_class_name, self[:pay_route_id])
    end

    def translate_refund_doc(resp_doc, refund_order)
      doc = doc_from_refund_resp(resp_doc, refund_order)

      if doc[:code] == 0
        doc[:data] ||= {}
        doc[:data].merge!(
          **basic_info,
          refund_id: refund_order.id,
          refund_status: 1,
          **refund_order.slice(:mch_refund_id, :refund_fee)
        )
        refund_order.update status: 1
        if doc[:data][:trade_state] == 13
          #puts "send unipay refund status to ELK"
          self.set_status 13
        end
      else
        refund_order.update status: -1
      end

      doc.merge!(debug_doc: resp_doc)
    end

    def translate_close_doc(resp_doc)
      doc = doc_from_close_resp(resp_doc)

      if doc[:code] == 0
        doc[:msg] = "SUCCESS"
        doc[:data] ||= {close_status: 0}
        doc[:data].merge!(basic_info)
        self.update trade_state: 3
      end
      doc.merge!(debug_doc: resp_doc)
    end


    def translate_refund_local_resp(refund_order)
      doc = {:code => 8}
      doc[:data] = {}
      doc[:data].merge!(
          **basic_info,
          refund_id: refund_order.id,
          refund_status: refund_order.status,
          **refund_order.slice(:mch_refund_id, :refund_fee)
      )
      return doc
    end

    def basic_info
      {**self.slice(:merchant_id, :mch_trade_id), trade_id: id}
    end

    def pay_type_wechat?
      pay_type.start_with? 'wechat'
    end

    def pay_type_alipapy?
      pay_type.start_with? 'alipay'
    end

    def pay_type_prefix
      pay_type.split('.').first
    end
  end
end

