# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class BalanceAccount
    include Mongoid::MyDbTools
    # include Mongoid::Timestamps

    # as_json_filter without:, with:
    #field :_id, type: Integer#, default: ->{ AutoIncId.get_next(self.class.name) } #资金账户ID，10位数字

    field :balance, type: Integer, default: 0  #资金账户余额, 分
    field :account_type, type: Integer, default: 1  #资金账户类型，默认为1，

    # field :allow_withdraw, type: Boolean, default: false # 是否允许提现
    # field :auto_withdraw, type: Boolean, default: false # 是否需要自动提现，前置条件 need_withdraw 为 true
    # field :withdraw_limit, type: Integer, default: 0 # 提现金额的最低限定，单位:分

    belongs_to :merchant, index: true, inverse_of: nil
    has_many :balance_logs

    index({merchant_id: 1, account_type: 1})

    def self.log(biz_id:, biz_type:, amount:, trade_at:, merchant_id:, account_type: 1, trans_out: nil)
      return if amount.to_i == 0
      ts = Time.current
      qdoc = { merchant_id: merchant_id, account_type: account_type }
      qdoc.merge!({ trans_out: trans_out }) if trans_out
      ba = self.where(qdoc).find_one_and_update(
        {
          :$setOnInsert => {created_at: ts},
          :$inc => {balance: amount},
          :$set => {updated_at: ts}
        },
        :upsert => true,
        :return_document => :after
      )

      ba.balance_logs.create!(
        biz_id: biz_id,
        biz_type: biz_type,
        balance_prev: ba.balance - amount,
        amount: amount,
        trade_at: trade_at
      )
    end
  end

  class BalanceLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) } #流水号，顺序递增的数字

    field :biz_id, type: String  #对应业务单号，支付入账为对应的 pay_order_id/refund_order_id
    # field :business_type, type: String   #业务类型，支付入账为对应的 pay_type
    field :biz_type, type: Integer   #业务名称，1. 交易支付，2. 支付手续费，3. 交易退款，4. 退费, 5.民生转账业务
    # field :payroll, type: Integer # 收支类型，1.收入， -1. 支出
    #
    field :balance_prev, type: Integer #上次结余
    field :amount, type: Integer #本次发生金额
    field :balance, type: Integer, default: ->{ balance_prev + amount }

    field :trade_at, type: Time #发生时间，时间戳，支付入账取支付成功时间

    # field :operator, type: String #操作员，保留字段
    # field :remark, type: String #备注

    belongs_to :balance_account, index: true
  end
end
