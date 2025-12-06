#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class RefundOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :refund_status, type: Integer, default: -1
    field :refund_fee, type: Integer
    field :refund_desc, type: String
    # field :mch_refund_id, type: String
    field :notify_url, type: String
    field :mch_refund_id, type: String
    field :pay_type, type: String #将支付时的支付方法冗余至此。


    belongs_to :pay_order, index: true
    belongs_to :merchant
    has_many :responses, inverse_of: 'refund_order'
    # has_many :bills
    # alias_attribute :trade_id, :pay_order_id
    # validates_numericality_of :refund_fee, only_integer: true, greater_than: 0
    index merchant_id: 1, pay_order_id: 1
    index({mch_refund_id: 1, merchant_id: 1}, unique: true)

    validates_presence_of  :mch_refund_id
    include OrderNotifyable

    before_create do |s|
      # 20220321 add 转账支付，不支持线上退
      app_raise :web_transfer_not_support if pay_order.web_transfer?
      s[:level_code] = Merchant.find(s.merchant_id).level_code
      # 20210118 add 如果是网关，并且是中投相关通道，不退手续费
      if pay_order.gateway_pay? || pay_order.web_transfer? && pay_order._type.in?(['Ns::PayOrder::Ztfzout', 'Ns::PayOrder::Ztfz', 'Ns::PayOrder::Zt'])
        all_refund_fee = RefundOrder.where(pay_order_id: pay_order_id, :refund_status.in => [0, 1]).sum(:refund_fee)
        app_raise :refund_fee_err if all_refund_fee + refund_fee > pay_order.settle_fee
        s[:refund_trade_fee] = 0
      else
        # 20200305 add 中投支持部分退款，先验证一次
        if s[:refund_list].present?
          # 部分退款时，最后一笔退款的处理
          all_refund_fee = RefundOrder.where(pay_order_id: pay_order_id, :refund_status.in => [0, 1]).sum(:refund_fee)
          if all_refund_fee + refund_fee > pay_order.total_fee
            # 大于直接报错
            app_raise :refund_fee_out_err
          elsif all_refund_fee + refund_fee == pay_order.total_fee
            # 等于就是最后一笔，这时候要用剩余手续费
            all_refund_trade_fee = RefundOrder.where(pay_order_id: pay_order_id, :refund_status.in => [0, 1]).sum(:refund_trade_fee)
            refund_trade_fee = pay_order.trade_fee - all_refund_trade_fee
          else
            # 小于的时候，要注意处理下多单退款时，总退款手续费，不能大于支付手续费
            if pay_order.pay_route[:is_out_fee]
              refund_list_total_fee = s[:refund_list].inject(0){ |sum, r| sum + r[:refund_fee] }
              refund_list_trade_fee = calc_trade_fee(refund_list_total_fee, pay_order.settle_rate)
              refund_list_settle_fee = refund_list_total_fee + refund_list_trade_fee
              refund_trade_fee = ((pay_order.trade_fee * refund_list_settle_fee).to_d / pay_order.total_fee).round(0).to_i
            else
              refund_trade_fee = ((pay_order.trade_fee * s[:refund_fee]).to_d / pay_order.total_fee).round(0).to_i
            end
            all_refund_trade_fee = RefundOrder.where(pay_order_id: pay_order_id, :refund_status.in => [0, 1]).sum(:refund_trade_fee)
            if refund_trade_fee + all_refund_trade_fee > pay_order.trade_fee
              refund_trade_fee = pay_order.trade_fee - all_refund_trade_fee
            end
          end
          # refund_trade_fee = ((pay_order.trade_fee * s[:refund_fee]).to_d / pay_order.total_fee).round(0).to_i
          app_raise :refund_fee_err if s[:refund_list].inject(0){ |sum, r| sum + r[:refund_fee] } + refund_trade_fee != s[:refund_fee]
          s[:refund_trade_fee] = refund_trade_fee # 目前有refund_list的情况才会记refund_trade_fee，后续看是否全部要加上
        end
      end
      # 验证在途是否够退款
      mc = MerchantConfig.where(merchant_id: merchant[:platform_merchant_id]).first
      # 必须要有refund_check == 1，才去验证
      if mc.try(:refund_check).to_i == 2
        rl = s[:refund_list]
        if rl.present?
          rl.each do |r|
            rd = DayBalanceIn.find_or_create_by(merchant_id: r[:merchant_id], w_date: Date.current)
            app_raise :balance_in_fee_err if r[:refund_fee] > rd.balance_in
          end
        else
          ro_settle_fee = s.refund_fee - s[:refund_trade_fee].to_i
          d = DayBalanceIn.find_or_create_by(merchant_id: s[:merchant_id], w_date: Date.current)
          app_raise :balance_in_fee_err if ro_settle_fee > d.balance_in
        end
      end
    end

    after_update do |s|
      # 20181212 add 冗余trade_order
      if refund_status_changed?
        TradeOrder.refund_order_add(s) if refund_status == 1
        if refund_status == 0
          TradeOrder.refund_order_succ(s)
          # 如果是担保消费的退款
          if s.pay_order[:pay_type] == 'snb.balance' && s.pay_order[:supplier_merchant_id].present?
            # 担保消费退款后，要将转入担保账户的钱返还给付款商户
            doc = {
              platform_merchant_id: merchant[:platform_merchant_id],
              payer_merchant_id: merchant.platform_merchant.dig(:snb_config, :guarant_id),
              payee_merchant_id: s.merchant_id,
              payer_merchant_info: Merchant.find(merchant.platform_merchant.dig(:snb_config, :guarant_id)).basic_info,
              payee_merchant_info: merchant.basic_info,
              amount: refund_fee,
              transfer_type: 'guarant_consume_refund',
              voucher: id,
              remarks: 'guarant_consume_refund',
              op_user_id: 1
            }
            tr = InternalTransfer.create!(doc)
            # 转出金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     51,
              amount:       -tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payer_merchant_id],
              account_type: 40
            )
            # 转入金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     51,
              amount:       tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payee_merchant_id],
              account_type: 40,
            )
            tr.update status: true
          end
          # 发送退款成功通知
          s.order_notified('refund_order')
          # 更新pay_order的royalty_params的settle_fee
          rps = RoyaltyParam.where(biz_id: pay_order_id).all
          rps.each do |rp|
            rl = refund_list.select{ |rl| rl[:merchant_id] == rp[:trans_in] }.first
            rp.inc(royalty_settle_fee: (-1 * rl[:refund_fee])) if rl.present?
          end if rps.present?
        end
        # 处理今日在途
        DayBalanceIn.in_log(s.pay_order, s) if refund_status == 1 || refund_status == 3
      end
    end

    STATUS = {
      'INIT'        => -1, # 初始化
      'SUCCESS'     => 0,  # 退款成功
      'PROCESSING'  => 1,  # 退款处理中
      'REFUNDCLOSE' => 2,  # 退款关闭
      'CHANGE'      => 3,  # 退款异常
      'FAIL'        => 3
    }

    def refund_data
      {
        refund_id:     _id,
        mch_refund_id: mch_refund_id,
        refund_fee:    refund_fee,
        refund_desc:   refund_desc,
        refund_status: refund_status
      }
    end

    # def refund_status=(v)
    #   self[:refund_status] = v if self[:refund_status].in?([-1, 1])
    # end
    # auto_sub_class # RefundOrder::Wechat  RefundOrder::Alipay
    class Wechat < self; end
    class Alipay < self; end
    class Ccb < self; end
    class Cmbc < self; end
    class Zf < self; end
    class Zt < self; end
    class Yz < self; end
    class Tl < self; end
    class Ztfz < self; end
    class Ztfzout < self; end
    class Hicard < self; end
    class Gzjszx < self; end
    class Jl < self; end
    class Zhifu < self; end
    class Snb < self; end
  end
end
