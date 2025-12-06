# frozen_string_literal: true

module Ns
  class CreditOrder

    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    include OrderNotifyable

    WARN = 1 # 预警天数

    field :mch_credit_id, type: String # 商户应收账单号
    field :start_at, type: Date
    field :expire_at, type: Date
    field :body, type: String # 订单内容
    # field :options_file, type: Array
    field :status, type: Integer, default: -1 # -1: 未结清, 0: 已结清, 3: 取消欠单
    field :total_fee, type: Integer # 分，账单金额
    field :capital_fee, type: Integer # 分，本金金额
    # field :penalty_fee, type: Integer # 分，罚息金额 # 弃用
    field :interest_fee, type: Integer, default: 0 # 利息金额
    field :punish_fee, type: Integer, default: 0 # 罚息金额
    field :break_fee, type: Integer, default: 0 # 违约金金额
    field :repay_fee, type: Integer, default: 0 # 分，还款金额，已抵金额
    field :reduct_fee, type: Integer, default: 0 # 分，减免金额
    field :reduct_memo, type: String # 减免备注
    # field :notify_url, type: String # 通知地址

    validates_numericality_of :total_fee, only_integer: true

    belongs_to :order, index: true
    belongs_to :merchant, index: true
    # has_many :credit_order_records
    has_many :audit_logs

    as_json_filter methods: %i[surplus_fee surplus_day over_day]

    before_create do |s|
      # s[:capital_fee] = s[:total_fee]
      s[:merchant_short_name] = merchant.business[:short_name]
      s[:parent_merchant_id] = merchant.parent_id
      s[:parent_merchant_short_name] = merchant.parent.business[:short_name]
      s[:platform_merchant_id] = merchant.platform_merchant_id
    end

    after_update do |s|
      if repay_fee_changed? || status_changed?
        s.credit_order_notified
      end
      # 此时还需要更新order的状态
      if status_changed? && status == 0
        if order.present?
          co_succ_count = CreditOrder.where(order_id: order_id, status: 0).count
          order.update(status: (co_succ_count == order.period_num ? 2 : 1))
        end
      end
    end

    STATUS = {
      -1 => '未结清',
      0 => '已结清',
      3 => '取消欠单',
    }

    # def update_co_and_generate_record s
    #   # 更新已还金额，更新状态
    #   pay_type = s === CmbcFund ? 'cmbc.fund' : s.pay_type
    #   body = s === CmbcFund ? s.try(:postscript) : s.body
    #   fee = s === CmbcFund ? s.tran_amount_fee : s.total_fee
    #   after_repay_fee = repay_fee + fee
    #   payment_fee = after_repay_fee + reduct_fee
    #   # 处理状态
    #   after_status = payment_fee >= total_fee ? 0 : status
    #   # 多余要记账到 account_type: 5
    #   if payment_fee > total_fee
    #     BalanceAccount.log(
    #       biz_id:       s.id,
    #       biz_type:     13,
    #       amount:       payment_fee - total_fee,
    #       trade_at:     s.trade_at,
    #       merchant_id:  merchant_id,
    #       account_type: 5
    #     )
    #   end
    #   update!(repay_fee: after_repay_fee, status: after_status)

    #   # 生成流水
    #   credit_order_records.create({
    #     repay_fee: fee,
    #     pay_type: pay_type,
    #     body: body,
    #     biz_id: s.id,
    #     order_at: created_at
    #   })
    # end

    # 结算
    def settle_credit fee
      after_repay_fee = repay_fee + fee
      doc = { repay_fee: after_repay_fee }
      if fee == surplus_fee # 结清
        doc.merge!({ status: 0 })
      end
      update!(doc)
      # generate_record(s) if s
      # 调账去平台商户
      doc = {
        platform_merchant_id: platform_merchant_id,
        payer_merchant_id: merchant_id,
        payee_merchant_id: platform_merchant_id,
        payer_merchant_info: Merchant.find(merchant_id).basic_info,
        payee_merchant_info: Merchant.find(platform_merchant_id).basic_info,
        amount: fee,
        transfer_type: 'settle_credit_auto_transfer',
        voucher: id,
        remarks: 'settle_credit_auto_transfer',
        op_user_id: 1
      }
      # 负数账单
      if fee < 0
        doc[:amount] = -1 * fee
        doc[:payer_merchant_id] = platform_merchant_id
        doc[:payee_merchant_id] = merchant_id
        doc[:payer_merchant_info] = Merchant.find(platform_merchant_id).basic_info
        doc[:payee_merchant_info] = Merchant.find(merchant_id).basic_info
      end
      tr = InternalTransfer.create!(doc)
      #转出金额
      BalanceAccount.log(
        biz_id:       tr.id,
        biz_type:     (fee > 0 ? 17 : 18),
        amount:       -tr.amount,
        trade_at:     tr.created_at,
        merchant_id:  tr[:payer_merchant_id],
        account_type: 1
      )
      # 转入金额
      BalanceAccount.log(
        biz_id:       tr.id,
        biz_type:     (fee > 0 ? 17 : 18),
        amount:       tr.amount,
        trade_at:     tr.created_at,
        merchant_id:  tr[:payee_merchant_id],
        account_type: 1,
      )
      tr.update status: true
    end

    # # 生成流水
    # def generate_record s
    #   if s === CmbcFund
    #     repay_fee = s.tran_amount_fee
    #     pay_type = 'cmbc.fund'
    #     body = s.try(:postscript)
    #   elsif s === PayOrder
    #     repay_fee = s.total_fee
    #     pay_type = s.pay_type
    #     body = s.body
    #   else
    #     repay_fee = s.amount
    #     pay_type = 'balance.account'
    #     body = '额度支付'
    #   end
    #   credit_order_records.create({
    #     repay_fee: repay_fee,
    #     pay_type: pay_type,
    #     body: body,
    #     biz_id: s.id,
    #     order_at: s.created_at
    #   })
    # end

    # 获取预警条件
    def self.warn_rule
      cons = []
      (WARN + 1).times do |i|
        cons << { :expire_at => (Date.current + i.day) }
      end
      cons
    end

    # 剩余欠款
    def surplus_fee
      # ((total_fee - (repay_fee + reduct_fee)) > 0) ? (total_fee - (repay_fee + reduct_fee)) : 0
      # 因为没有超额，所以剩余欠款肯定不会有负数，直接减就行
      # (total_fee + penalty_fee.to_i) - (repay_fee + reduct_fee)
      (total_fee + punish_fee.to_i + break_fee.to_i) - (repay_fee + reduct_fee)
    end

    # 剩余天数，负数即逾期
    def surplus_day
      ((expire_at - Date.current).to_i >= 0) ? ((expire_at - Date.current).to_i + 1) : 0
    end

    # 剩余天数绝对值，逾期多少天
    def over_day
      ((Date.current - expire_at).to_i > 0) ? (Date.current - expire_at).to_i : 0
    end

    # 发送提醒
    def notice
      if surplus_day > 0
        # 提前
        notice_content(1)
      elsif surplus_day == 0 && over_day == 0
        # 当天
        notice_content(2)
      else
        # 逾期
        notice_content(3)
      end
    end

    # 提醒内容
    def notice_content notice_type
      if merchant.platform_merchant.dig(:credit_order_config, :mp_notice)
        Job::NoticeMp.make_job({
          # notice_type: notice_type,
          merchant_id: merchant.id,
          co_id: id,
        }.compact)
      elsif merchant.owner[:mobile].present?
        Job::NoticeSms.make_job({
          mobile: merchant.owner[:mobile],
          notice_type: notice_type,
          merchant_id: merchant.id,
          co_id: id,
          # surplus_fee: surplus_fee.to_yuan,
          # total_fee: total_fee.to_yuan,
        }.compact)
      end
      # if merchant.owner[:email].present?
      #   Job::NoticeEmail.send!({
      #     email: merchant.owner[:email],
      #     notice_type: notice_type,
      #     short_name: merchant.platform_merchant.business[:short_name],
      #     co_id: id,
      #     surplus_day: surplus_day,
      #     over_day: over_day,
      #     surplus_fee: surplus_fee.to_yuan,
      #     total_fee: total_fee.to_yuan,
      #     expire_at: expire_at.strftime('%Y-%m-%d')
      #   }.compact)
      # end
    end

    # 计算利息时可以保留利率到小数点后四位
    def calc_interest_fee(fee, rate)
      ((fee.to_i * rate.to_i).to_d / 1000000).round(0).to_i
    end

    # 计算罚息和违约金
    def punish_and_break
      co = self
      doc = calc_punish_and_break
      co.update(punish_fee: co.punish_fee.to_i + doc[:need_punish_fee]) if doc[:need_punish_fee] > 0
      co.update(break_fee: co.break_fee.to_i + doc[:need_break_fee]) if doc[:need_break_fee] > 0
    end

    def calc_punish_and_break
      co = self
      # 罚息
      need_punish_fee = 0
      if co[:have_punish] && co[:punish_rate].to_i > 0
        if co[:punish_type] == 3
          need_punish_fee = calc_interest_fee(co[:capital_fee].to_i + co[:interest_fee].to_i, co[:punish_rate].to_i)
        elsif co[:punish_type] == 4
          need_punish_fee = calc_interest_fee(co[:capital_fee].to_i, co[:punish_rate].to_i)
        elsif co[:punish_type] == 5
          if order_id.present?
            cos = CreditOrder.where(order_id: order_id, status: -1).all.to_a
            if cos.count > 0
              Order::DAY_SUM[order_id] = cos.inject(0){ |sum, c| sum + c.repay_fees_doc[:capital_fee] } if Order::DAY_SUM[order_id].blank?
              need_punish_fee = calc_interest_fee(Order::DAY_SUM[order_id], co[:punish_rate].to_i)
            end
          end
        else
          doc = co.repay_fees_doc
          if co[:punish_type] == 1
            need_punish_fee = calc_interest_fee(doc[:capital_fee] + doc[:interest_fee], co[:punish_rate].to_i)
          else
            need_punish_fee = calc_interest_fee(doc[:capital_fee], co[:punish_rate].to_i)
          end
        end
      end
      # 违约金
      need_break_fee = 0
      if co[:have_break] && co[:break_rate].to_i > 0
        if co[:break_type] == 3
          need_break_fee = calc_interest_fee(co[:capital_fee].to_i + co[:interest_fee].to_i, co[:break_rate].to_i)
        elsif co[:break_type] == 4
          need_break_fee = calc_interest_fee(co[:capital_fee].to_i, co[:break_rate].to_i)
        elsif co[:break_type] == 5
          if order_id.present?
            cos = CreditOrder.where(order_id: order_id, status: -1).all.to_a
            if cos.count > 0
              Order::DAY_SUM[order_id] = cos.inject(0){ |sum, c| sum + c.repay_fees_doc[:capital_fee] } if Order::DAY_SUM[order_id].blank?
              need_break_fee = calc_interest_fee(Order::DAY_SUM[order_id], co[:break_rate].to_i)
            end
          end
        else
          doc = co.repay_fees_doc
          if co[:break_type] == 1
            need_break_fee = calc_interest_fee(doc[:capital_fee] + doc[:interest_fee], co[:break_rate].to_i)
          else
            need_break_fee = calc_interest_fee(doc[:capital_fee], co[:break_rate].to_i)
          end
        end
      end
      { need_punish_fee: need_punish_fee, need_break_fee: need_break_fee }
    end

    def repay_fees_doc
      co = self
      repay_order = co[:repay_order].to_a
      capital_fee = co.capital_fee.to_i
      interest_fee = co.interest_fee.to_i
      punish_fee = co.punish_fee.to_i
      break_fee = co.break_fee.to_i
      repay_fee = co.repay_fee
      repay_order.each do |r|
        break if repay_fee <= 0
        case r
        when 1
          if capital_fee > repay_fee
            capital_fee -= repay_fee
            repay_fee = 0
          else
            repay_fee -= capital_fee
            capital_fee = 0
          end
        when 2
          if interest_fee > repay_fee
            interest_fee -= repay_fee
            repay_fee = 0
          else
            repay_fee -= interest_fee
            interest_fee = 0
          end
        when 3
          if punish_fee > repay_fee
            punish_fee -= repay_fee
            repay_fee = 0
          else
            repay_fee -= punish_fee
            punish_fee = 0
          end
        when 4
          if break_fee > repay_fee
            break_fee -= repay_fee
            repay_fee = 0
          else
            repay_fee -= break_fee
            break_fee = 0
          end
        else
        end
      end
      {
        capital_fee: capital_fee,
        interest_fee: interest_fee,
        punish_fee: punish_fee,
        break_fee: break_fee,
        repay_fee: repay_fee,
      }
    end

  end

  # class CreditOrderRecord
  #   include Mongoid::MyDbTools
  #   include Mongoid::Timestamps

  #   field :body, type: String # 支付内容
  #   field :order_at, type: Time # 出单日期
  #   field :repay_fee, type: Integer # 本次支付金额
  #   field :pay_type, type: String # 支付方式
  #   field :biz_id, type: BSON::ObjectId # 业务单号

  #   belongs_to :credit_order
  # end
end
