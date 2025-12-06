# frozen_string_literal: true

module Ns
  class TradeOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :merchant_id, type: String
    field :level_code, type: String
    field :partner_mch_id, type: String
    field :business_short_name, type: String
    field :corporate_full_name, type: String
    field :platform_merchant_id, type: String
    field :platform_partner_mch_id, type: String
    field :platform_business_short_name, type: String
    field :platform_corporate_full_name, type: String
    field :parent_merchant_id, type: String
    field :parent_partner_mch_id, type: String
    field :parent_business_short_name, type: String
    field :parent_corporate_full_name, type: String

    # field :pay_order_id, type: BSON::ObjectId # 如果是退款单，就有这条参数
    field :biz_id, type: BSON::ObjectId
    field :mch_biz_id, type: String
    field :out_biz_id, type: String
    field :total_fee, type: Integer
    # 已认领金额
    field :received_fee, type: Integer, default: 0
    # field :refund_fee, type: Integer # 如果pay_order有退款，就有值
    field :op_user_id, type: String
    field :trade_status, type: Integer
    field :user_info, type: String
    field :remarks, type: String

    as_json_filter methods: %i[unreceived_fee]

    # belongs_to :merchant

    validates_uniqueness_of :biz_id, unless: Proc.new{ |s| s._type['InternalTransfer'] || s._type['AuthDeduct'] }
    index biz_id: 1
    index({ biz_id: 1, _type: 1 }, unique: true)
    index merchant_id: 1
    index created_at: 1, trade_status: 1, level_code: 1

    belongs_to :merchant

    TYPES_DESC = {
      'Ns::TradeOrder::Income::Wechat'           => '支付: 微信',
      'Ns::TradeOrder::Income::Alipay'           => '支付: 支付宝',
      'Ns::TradeOrder::Income::Unionpay'         => '支付: 银联',
      'Ns::TradeOrder::Income::BankCard'         => '支付: 刷卡',
      'Ns::TradeOrder::Income::Inward'           => '支付: 代收',
      'Ns::TradeOrder::Income::Gateway'          => '支付: 网关',
      'Ns::TradeOrder::Income::Transfer'         => '支付: 转账',
      'Ns::TradeOrder::Income::CmbcFund'         => '网银转账',
      'Ns::TradeOrder::Income::InternalTransfer' => '调账收入',
      'Ns::TradeOrder::Income::AuthDeduct'       => '授权收款收入',
      'Ns::TradeOrder::Income::Snb'              => '余额支付收入',
      'Ns::TradeOrder::Income::Wqf'              => '微企付收入',
      'Ns::TradeOrder::Expend::Wechat'           => '退款: 微信',
      'Ns::TradeOrder::Expend::Alipay'           => '退款: 支付宝',
      'Ns::TradeOrder::Expend::Unionpay'         => '退款: 银联',
      'Ns::TradeOrder::Expend::BankCard'         => '退款: 刷卡',
      'Ns::TradeOrder::Expend::Gateway'          => '退款: 网关',
      'Ns::TradeOrder::Expend::Transfer'         => '退款: 转账',
      'Ns::TradeOrder::Expend::InternalTransfer' => '调账支出',
      'Ns::TradeOrder::Expend::Withdraw'         => '提现支出',
      'Ns::TradeOrder::Expend::AuthDeduct'       => '授权收款支出',
      'Ns::TradeOrder::Expend::Snb'              => '余额支付退款',
    }

    PAY_TYPE_DESC = {
      'wechat.scan'     => '微信正扫',
      'wechat.jsurl'    => '微信公众号-跳转',
      'wechat.jsapi'    => '微信公众号',
      'wechat.jsminipg' => '微信小程序',
      'wechat.wap'      => '微信wap',
      'wechat.app'      => '微信app',
      'wechat.micro'    => '微信反扫',
      'alipay.scan'     => '支付宝正扫',
      'alipay.jsapi'    => '支付宝服务窗',
      'alipay.wap'      => '支付宝wap',
      'alipay.app'      => '支付宝app',
      'alipay.micro'    => '支付宝反扫',
      'unionpay.scan'   => '银联正扫',
      'unionpay.micro'  => '银联反扫',
      'ecp.transfer'    => '转账支付',
      'bank_card.init'  => '银行卡支付',
      'bank_card.credit' => '信用卡支付',
      'bank_card.deposit' => '储蓄卡支付',
      'inward.collection' => '代收',
      'gateway.b2b' => '网关支付(b2b)',
      'gateway.b2cdeposit' => '网关支付(b2c储蓄卡)',
      'gateway.b2ccredit' => '网关支付(b2c信用卡)',
      'snb.balance' => '余额支付',
      'web.transfer' => '转账支付',
      'wqf.h5'          => '微企付H5',
      'wqf.app'         => '微企付APP',
    }

    FRONT_PAY_TYPE_DESC ={
      "common.micro" => "统一反扫",
      "wechat.micro" => "微信（反扫）",
      "wechat.scan" => "微信（正扫）",
      "wechat.jsapi" => "微信公众号-原生",
      "wechat.jsminipg" => "微信小程序",
      "wechat.app" => "微信APP",
      "wechat.jsurl" => "微信公众号-跳转",
      "wechat.wap" => "微信WAP（H5）",
      "alipay.micro" => '支付宝（反扫）',
      "alipay.scan" => '支付宝（正扫）',
      'alipay.jsapi' => '支付宝服务窗',
      'alipay.app' => '支付宝APP',
      'unionpay.scan' => '银联正扫',
      'unionpay.micro' => '银联反扫',
      "bank_card.init" => '刷卡初始化',
      "bank_card.deposit" => '储蓄卡刷卡',
      "bank_card.credit" => '信用卡刷卡',
      "bank.card.init" => '刷卡初始化',
      "bank.card.deposit" => '储蓄卡刷卡',
      "bank.card.credit" => '信用卡刷卡',
      "pooul.preorder" => '预下单支付',
      "cmbc.fund" => '转账支付',
      "ecp.transfer" => '定向转账支付',
      "quickpay.credit" => "信用卡",
      'quickpay.deposit' => '储蓄卡',
      'inward.collection' => '代收',
      'gateway.pay' => '网关支付',
      'cashier.init' => '收银台初始化',
      'gateway.b2b' => '网关支付(b2b)',
      'gateway.b2cdeposit' => '网关支付(b2c储蓄卡)',
      'gateway.b2ccredit' => '网关支付(b2c信用卡)',
      'snb.balance' => '余额支付',
      'web.transfer' => '转账支付',
      'wqf.h5'          => '微企付H5',
      'wqf.app'         => '微企付APP',
    }

    STATUS = {
      'SUCCESS'        => 0, # 交易成功
      'REFUND'         => 1, # pay_order 已申请退款
      'PROCESS'        => 2, # refund 退款处理中
      'REFUND_SUCCESS' => 3, # refund 退款成功
      'PARTIAL_PAID'   => 7, # pay_order部分付款
      'OVER_PAID'      => 8, # pay_order超额付款
    }

    STATUS_DESC = {
      0 => '交易成功',
      1 => '已申请退款',
      2 => '退款中',
      3 => '退款成功',
      7 => '部分付款',
      8 => '超额付款',
    }

    CHANNEL_TYPE_DESC = {
      'Wechat'   => '微信官方',
      'Alipay'   => '支付宝官方',
      'Ccb'      => '建行',
      'Cmbc'     => '民生',
      'Zf'       => '中付',
      'Ecp'      => '分销易',
      'Yz'       => '云卓',
      'Zt'       => '中投',
      'Ztfz'     => '中投分账',
      'Hicard'   => '汇卡',
      'Ztfzout'  => '中投分账(外部)',
      'Tl'       => '通联',
      'Ddy'      => '大都云',
      'Jl'       => '嘉联',
      'Zhifu'    => '智付',
      'Snb'      => '苏宁',
      'Wqf'      => '微企付',
    }

    PlatformMerchantKeys = {
      merchant_id: :platform_merchant_id,
      partner_mch_id: :platform_partner_mch_id,
      business_short_name: :platform_business_short_name,
      corporate_full_name: :platform_corporate_full_name
    }

    ParentMerchantKeys = {
      merchant_id: :parent_merchant_id,
      partner_mch_id: :parent_partner_mch_id,
      business_short_name: :parent_business_short_name,
      corporate_full_name: :parent_corporate_full_name
    }

    def unreceived_fee
      self[:total_fee] - self[:received_fee].to_i
    end

    # pay_order支付成功
    def self.pay_order_add s
      doc = s.merchant_info
      .merge(s.platform_merchant_info)
      .merge(s.parent_merchant_info)
      .merge({
        level_code: s.level_code,
        biz_id: s._id,
        mch_biz_id: s.mch_trade_id,
        out_biz_id: s.out_trade_id,
        pay_type: s.pay_type,
        channel_type: s.short_class_name,
        refund_fee: 0,
        total_fee: s.total_fee,
        op_user_id: s.op_user_id,
        buyer_logon_id: s.try(:buyer_logon_id),
        trade_status: s.trade_state,
        attach: s.try(:attach),
        remarks: s.body,
        created_at: s.updated_at,
        updated_at: s.updated_at
      }) + s.slice(:settle_rate, :trade_fee, :settle_fee, :settle_status, :actual_fee, :writeoff_state, :extend_data, :extend_msg, :supplier_merchant_id)
      items = Item::PayOrder.where(merchant_id: s.platform_merchant_id).pluck(:en_name).map(&:to_sym)
      doc.merge!(s.slice(*items)) if items.count > 0
      # 20210709 add 增加昵称和头像的获取
      doc.merge!(s.slice(:nick_name, :avatar_url).to_h)
      if s.pay_type_wechat?
        # 微信认证过的用户需要找到，然后把real_name取过来
        # doc[:user_info] = s.try(:openid)
        acct = s.jsminipg_pay? ? SnsAccount::Wechat.where(wx_minipg_openid: s.try(:sub_openid)).first : SnsAccount::Wechat.where(wx_mp_openid: (s.try(:openid) || s.try(:sub_openid))).first
        doc[:user_info] = acct.try(:user).try(:real_name) ? acct.user.real_name : s.try(:openid)
        doc[:user_info] = [doc[:user_info], s[:identify_extra]].join(',') if s[:identify_extra].present?
        to = TradeOrder::Income::Wechat.create!(doc)
      elsif s.pay_type_alipay?
        # 支付宝认证过的用户需要找到，然后把real_name取过来
        # doc[:user_info] = s.try(:buyer_id)
        acct = SnsAccount::Alipay.where(id: s.try(:buyer_id)).first
        doc[:user_info] = acct.try(:user).try(:real_name) ? acct.user.real_name : s.try(:buyer_id)
        doc[:user_info] = [doc[:user_info], s[:identify_extra]].join(',') if s[:identify_extra].present?
        to = TradeOrder::Income::Alipay.create!(doc)
      elsif s.unionpay?
        doc[:user_info] = s[:user_info]
        to = TradeOrder::Income::Unionpay.create!(doc)
      elsif s.ecp_transfer?
        doc[:user_info] = s[:user_info]
        to = TradeOrder::Income::Ecp.create!(doc)
      elsif s.bank_card?
        doc[:user_info] = s[:user_info]
        to = TradeOrder::Income::BankCard.create!(doc)
      elsif s.quickpay?
        doc[:user_info] = s[:account_name]
        to = TradeOrder::Income::Quickpay.create!(doc)
      elsif s.inward?
        doc[:user_info] = BankCard.find(s[:bank_card_id]).owner_name
        to = TradeOrder::Income::Inward.create!(doc)
      elsif s.gateway_pay?
        doc[:user_info] = ''
        to = TradeOrder::Income::Gateway.create!(doc)
      elsif s.web_transfer?
        doc[:user_info] = ''
        to = TradeOrder::Income::Transfer.create!(doc)
      elsif s.snb_balance?
        doc[:user_info] = s[:user_info]
        to = TradeOrder::Income::Snb.create!(doc)
      elsif s.wqf?
        doc[:user_info] = s[:user_info]
        to = TradeOrder::Income::Wqf.create!(doc)
      end
      # 20201204 add 成功后要加上认款
      if s[:receives].present?
        s[:receives].each do |r|
          doc = {
            biz_id: to.id,
            platform_merchant_id: to[:platform_merchant_id],
            up_merchant_id: r[:merchant_id],
            sub_merchant_id: to[:merchant_id],
            receive_fee: r[:receive_fee],
            note: '交易前认款',
          }
          ReceiveOrder::TradeOrder.create!(doc)
        end
      end
    end

    # refund_order申请退款
    def self.refund_order_add s, status = 2
      po = s.pay_order
      doc = po.merchant_info
      .merge(po.platform_merchant_info)
      .merge(po.parent_merchant_info)
      .merge({
        level_code: s.level_code,
        pay_order_id: po._id,
        biz_id: s._id,
        mch_biz_id: s.mch_refund_id,
        total_fee: -(s.refund_fee),
        trade_status: status,
        remarks: s.refund_desc,
        created_at: s.updated_at,
        updated_at: s.updated_at
      })
      if po.pay_type_wechat?
        TradeOrder::Expend::Wechat.create!(doc)
      elsif po.pay_type_alipay?
        TradeOrder::Expend::Alipay.create!(doc)
      elsif po.unionpay?
        TradeOrder::Expend::Unionpay.create!(doc)
      elsif po.bank_card?
        TradeOrder::Expend::BankCard.create!(doc)
      elsif po.gateway_pay?
        TradeOrder::Expend::Gateway.create!(doc)
      elsif po.web_transfer?
        TradeOrder::Expend::Transfer.create!(doc)
      elsif po.inward?
        TradeOrder::Expend::Inward.create!(doc)
      elsif po.snb_balance?
        TradeOrder::Expend::Snb.create!(doc)
      end
      TradeOrder.find_by(biz_id: po._id).inc(refund_fee: s.refund_fee)
      TradeOrder.find_by(biz_id: po._id).update(trade_status: 1)
    end

    # refund_order更新状态，退款成功
    def self.refund_order_succ s
      to = TradeOrder.where(biz_id: s._id).first
      if to
        to.update(trade_status: 3)
      else
        refund_order_add(s, 3)
      end
    end

    # cmbc_fund创建
    def self.cmbc_fund_add s
      doc = s.merchant_info
      .merge(s.platform_merchant_info)
      .merge(s.parent_merchant_info)
      .merge({
        level_code: s.level_code,
        biz_id: s._id,
        out_biz_id: s.reqSeq,
        channel_type: s[:channel_type],
        total_fee: s.tran_amount_fee,
        trade_fee: 0,
        settle_fee: s.tran_amount_fee,
        trade_status: 0,
        user_info: "#{ s.try(:draweeAccName) }, #{ s.try(:draweeAccNo) }",
        remarks: "#{ s.try(:summary) }, #{ s.try(:postscript) }",
        created_at: s.created_at,
        updated_at: s.created_at
      })
      TradeOrder::Income::CmbcFund.create!(doc)
    end

    # internal_transfer创建
    def self.internal_transfer_add s
      if s.payer_merchant_id.present?
        # 付款人信息
        doc = s.payer_merchant_info
        .merge(s.platform_merchant_info)
        .merge(s.payer_parent_merchant_info)
        .merge({
          level_code: s.payer_level_code,
          biz_id: s._id,
          op_user_id: s.try(:op_user_id),
          total_fee: -(s.amount),
          trade_status: 0,
          user_info: "#{ s.payee_merchant_info[:business_short_name] }, #{ s.payee_merchant_info[:partner_mch_id] }",
          biz_type: s.transfer_type,
          remarks: s.remarks,
          created_at: s.created_at,
          updated_at: s.created_at
        })
        TradeOrder::Expend::InternalTransfer.create!(doc)
      end
      if s.payee_merchant_id.present?
        # 收款人信息
        doc = s.payee_merchant_info
        .merge(s.platform_merchant_info)
        .merge(s.payee_parent_merchant_info)
        .merge({
          level_code: s.payee_level_code,
          biz_id: s._id,
          op_user_id: s.try(:op_user_id),
          total_fee: s.amount,
          trade_status: 0,
          user_info: "#{ s.payer_merchant_info[:business_short_name] }, #{ s.payer_merchant_info[:partner_mch_id] }",
          biz_type: s.transfer_type,
          remarks: s.remarks,
          created_at: s.created_at,
          updated_at: s.created_at
        })
        TradeOrder::Income::InternalTransfer.create!(doc)
      end
    end

    # 提现成功时
    def self.withdraw_add s
      doc = s.merchant_info
      .merge(s.platform_merchant_info)
      .merge(s.parent_merchant_info)
      .merge({
        level_code: s.level_code,
        biz_id: s._id,
        mch_biz_id: s.mch_withdraw_id,
        out_biz_id: s.insId,
        op_user_id: s.try(:op_user_id),
        withdraw_type: s.withdraw_type,
        total_fee: -(s.amount),
        trade_fee: s.trade_fee,
        trade_status: 0,
        user_info: "#{ s.merchant_info[:business_short_name] }, #{ s.merchant_info[:partner_mch_id] }",
        remarks: s[:remarks],
        created_at: s.created_at,
        updated_at: s.updated_at
      })
      TradeOrder::Expend::Withdraw.create!(doc)
    end

    # 授权收款成功时
    def self.auth_deduct_add s
      # 授权收款 收钱的商户
      doc = s.merchant_info
      .merge(s.platform_merchant_info)
      .merge(s.parent_merchant_info)
      .merge({
        level_code: s.level_code,
        biz_id: s._id,
        mch_biz_id: s.mch_deduct_id,
        out_biz_id: s.insId,
        op_user_id: s.try(:op_user_id),
        total_fee: s.amount,
        trade_status: 0,
        user_info: "#{ s.target_merchant_info[:business_short_name] }, #{ s.target_merchant_info[:partner_mch_id] }",
        remarks: s.remarks,
        created_at: s.created_at,
        updated_at: s.updated_at
      })
      TradeOrder::Income::AuthDeduct.create!(doc)
      # 授权收款 付钱的商户
      doc = s.target_merchant_info
      .merge(s.target_platform_merchant_info)
      .merge(s.target_parent_merchant_info)
      .merge({
        level_code: s.target_level_code,
        biz_id: s._id,
        mch_biz_id: s.mch_deduct_id,
        out_biz_id: s.insId,
        op_user_id: s.try(:op_user_id),
        total_fee: -(s.amount),
        trade_status: 0,
        user_info: "#{ s.merchant_info[:business_short_name] }, #{ s.merchant_info[:partner_mch_id] }",
        remarks: s.remarks,
        created_at: s.created_at,
        updated_at: s.updated_at
      })
      TradeOrder::Expend::AuthDeduct.create!(doc)
    end

    class Income < self

      class Wechat < self; end
      class Alipay < self; end
      class Unionpay < self; end
      class Quickpay < self; end
      class Inward < self; end
      class Gateway < self; end
      class Transfer < self; end
      class BankCard < self; end
      class Ecp < self; end
      class CmbcFund < self; end
      class InternalTransfer < self; end
      class AuthDeduct < self; end
      class Snb < self; end
      class Wqf < self; end

    end

    class Expend < self

      class Wechat < self; end
      class Alipay < self; end
      class Unionpay < self; end
      class Quickpay < self; end
      class Inward < self; end
      class Gateway < self; end
      class Transfer < self; end
      class BankCard < self; end
      class InternalTransfer < self; end
      class Withdraw < self; end
      class AuthDeduct < self; end
      class Snb < self; end

    end

  end
end
