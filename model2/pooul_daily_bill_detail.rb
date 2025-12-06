# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PooulDailyBillDetail
    include Mongoid::MyDbTools
    field :_id, type: Integer, default: -> { AutoIncId.get_next(:PooulDailyBillDetail) }
    field :appid, type: String
    field :openid, type: String
    field :subject, type: String

    field :total_fee, type: Integer, default: 0 # 交易金额
    # field :platform_settle_rate, type: Integer
    # field :platform_trade_fee, type: Integer, default: ->{ ((total_fee * platform_settle_rate).to_d / 10000).round(0) }
    # field :platform_settle_fee, type: Integer, default: -> { total_fee - platform_trade_fee }
    #
    # field :tenant_settle_rate, type: Integer
    # field :tenant_trade_fee, type: Integer, default: ->{ ((total_fee * tenant_settle_rate).to_d / 10000).round(0) }
    # field :tenant_settle_fee, type: Integer, default: -> { total_fee - tenant_trade_fee }

    field :refund_fee, type: Integer, default: 0

    field :trade_at, type: Time
    field :created_at, type: Time

    belongs_to :pooul_daily_bill_summary, index: true
    belongs_to :merchant, index: true, inverse_of: nil
    belongs_to :pay_order, index: true, inverse_of: nil
    belongs_to :refund_order, index: true, inverse_of: nil

    before_create do |s|
      if s[:trade_state] == 1
        # 退款单是要我们计算手续费的，而中投分账有关的不能按照这个规则来计算，按照中投分账的计算规则来
        if s._type == 'Ns::PooulDailyBillDetail::Ztfz' || s._type == 'Ns::PooulDailyBillDetail::Ztfzout'
          s[:trade_fee] = -1 * (s.refund_order[:refund_trade_fee].present? ? s.refund_order[:refund_trade_fee] : ((pay_order.trade_fee * s.refund_order[:refund_fee]).to_d / pay_order.total_fee).round(0).to_i)
          s[:settle_fee] = s[:total_fee] - s[:trade_fee]
        else
          if pay_order.pay_route[:is_out_fee]
            # 外收先不改 todo
            s[:trade_fee] = -1 * calc_trade_fee(s[:settle_rate], s[:refund_fee])
            s[:settle_fee] = s[:total_fee] - s[:trade_fee]
          elsif s._type == 'Ns::PooulDailyBillDetail::Zhifu'
            # 智付规则比较特殊，退还手续费 = 已收手续费 - 应收手续费
            # 直接取对账单中的
            s[:settle_fee] = s[:total_fee] - s[:trade_fee]
          else
            # 20211213 add 非外收时，按照正常规则计算手续费
            all_refund_fee = 0
            all_trade_fee = 0
            # 先算出往期退款总手续费
            PooulDailyBillDetail.where(pay_order_id: s[:pay_order_id]).asc(:id).each do |ro|
              if s._type == 'Ns::PooulDailyBillDetail::Zt'
                ro[:trade_fee] = ((pay_order.trade_fee * ro[:refund_fee]).to_d / pay_order.total_fee).round(0).to_i
              else
                ro[:trade_fee] = calc_trade_fee(s[:settle_rate], ro[:refund_fee])
              end
              if (all_trade_fee + ro[:trade_fee]) > pay_order.trade_fee
                ro[:trade_fee] = pay_order.trade_fee - all_trade_fee
              elsif all_refund_fee + ro[:refund_fee] == pay_order.total_fee
                ro[:trade_fee] = pay_order.trade_fee - all_trade_fee
              end
              all_refund_fee += ro[:refund_fee]
              all_trade_fee += ro[:trade_fee]
            end
            # 再算出本次退款手续费
            if s._type == 'Ns::PooulDailyBillDetail::Zt'
              s[:trade_fee] = ((pay_order.trade_fee * s[:refund_fee]).to_d / pay_order.total_fee).round(0).to_i
            else
              s[:trade_fee] = calc_trade_fee(s[:settle_rate], s[:refund_fee])
            end
            if (all_trade_fee + s[:trade_fee]) > pay_order.trade_fee
              s[:trade_fee] = pay_order.trade_fee - all_trade_fee
            elsif all_refund_fee + s[:refund_fee] == pay_order.total_fee
              s[:trade_fee] = pay_order.trade_fee - all_trade_fee
            end
            s[:trade_fee] = -1 * s[:trade_fee]
            s[:settle_fee] = s[:total_fee] - s[:trade_fee]
          end
        end
      end
    end

    PROVISION_SETTLE_ACCOUNT_TYPE = {
      'Ns::PooulDailyBillDetail::Yz' => 2,
      'Ns::PooulDailyBillDetail::Ztfz' => 3,
      'Ns::PooulDailyBillDetail::Ztfzout' => 3,
      'Ns::PooulDailyBillDetail::Snb' => 40,
    }

    def get_account_type
      s = self
      # 苏宁就直接返回了，不加settle_method了
      return 40 if s._type == 'Ns::PooulDailyBillDetail::Snb'
      if s[:settle_method].nil? || s[:settle_method] == 1
        1
      elsif s[:settle_method] == 2
        PROVISION_SETTLE_ACCOUNT_TYPE[s._type]
      else
      end
    end

    def yz_bill?
      _type['Yz']
    end

    after_create do |s|
      # 为pay_order和refund_order更新settle_state
      if s[:pay_order_id].present? && s[:refund_order_id].blank?
        pay_order.set(settle_state: 2)
      elsif s[:refund_order_id].present?
        refund_order&.set(settle_state: 2)
      end
      s.balance_log
    end

    def balance_log
      s = self
      # 20220108 如果是支付完就要记账，那么对账单不能重复再记
      return if s.pay_order[:speedy_account]
      if trade_state == 0
        # 如果是苏宁的，则从担保户出给supplier_merchant
        if s._type == 'Ns::PooulDailyBillDetail::Snb'
          if s[:confirm_fee] > 0
            pm = s.merchant.platform_merchant
            doc = {
              platform_merchant_id: s[:platform_merchant_id],
              payer_merchant_id: pm.dig(:snb_config, :guarant_id),
              payee_merchant_id: s.pay_order[:supplier_merchant_id],
              payer_merchant_info: Merchant.find(pm.dig(:snb_config, :guarant_id)).basic_info,
              payee_merchant_info: Merchant.find(s.pay_order[:supplier_merchant_id]).basic_info,
              amount: s[:confirm_fee],
              transfer_type: 'auto_confirm_settle',
              voucher: s[:pay_order_id],
              remarks: 'auto_confirm_settle',
              op_user_id: 1
            }
            tr = InternalTransfer.create!(doc)
            #转出金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     52,
              amount:       -tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payer_merchant_id],
              account_type: get_account_type
            )
            # 转入金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     52,
              amount:       tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payee_merchant_id],
              account_type: get_account_type,
            )
            tr.update status: true
          end
          return
        end
        BalanceAccount.log(
          biz_id:       s[:pay_order_id],
          biz_type:     1,
          amount:       s.total_fee,
          trade_at:     s.trade_at,
          merchant_id:  s[:merchant_id],
          account_type: get_account_type
        )
        BalanceAccount.log(
          biz_id:       s[:pay_order_id],
          biz_type:     2,
          amount:       -s[:trade_fee],
          trade_at:     s.trade_at,
          merchant_id:  s[:merchant_id],
          account_type: get_account_type
        )
        royalties = RoyaltyParam.where(biz_id: s[:pay_order_id]).all
        if royalties.present?
          royalties.each do |r|
            next unless r[:royalty_fee].to_i > 0
            next if r[:trans_in] == s[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
            doc = {
              platform_merchant_id: s[:platform_merchant_id],
              payer_merchant_id: s[:merchant_id],
              payee_merchant_id: r[:trans_in],
              payer_merchant_info: Merchant.find(s[:merchant_id]).basic_info,
              payee_merchant_info: Merchant.find(r[:trans_in]).basic_info,
              amount: r[:royalty_fee],
              transfer_type: 'auto_settle',
              voucher: s[:pay_order_id],
              remarks: 'auto_settle',
              op_user_id: 1
            }
            tr = InternalTransfer.create!(doc)
            #转出金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     7,
              amount:       -tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payer_merchant_id],
              account_type: get_account_type
            )
            # 转入金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     7,
              amount:       tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payee_merchant_id],
              account_type: get_account_type,
              trans_out:    (yz_bill? ? tr[:payer_merchant_id] : nil)
            )
            tr.update status: true
          end
        end
      elsif trade_state == 1
        return if s._type == 'Ns::PooulDailyBillDetail::Snb' # 苏宁的退款在退款时已经返还记账
        return if refund_order.blank?
        if refund_order[:refund_list].blank?
          # 20200305 add 分账部分退款 兼容之前的全额退款
          # 必须要全额退款
          # 这里分账的退回，是按照全额来退的，会对不上
          royalties = RoyaltyParam.where(biz_id: s[:pay_order_id]).all
          if royalties.present?
            royalties.each do |r|
              next unless r[:royalty_fee].to_i > 0
              next if r[:trans_in] == s[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
              doc = {
                platform_merchant_id: s[:platform_merchant_id],
                payer_merchant_id: r[:trans_in],
                payee_merchant_id: s[:merchant_id],
                payer_merchant_info: Merchant.find(r[:trans_in]).basic_info,
                payee_merchant_info: Merchant.find(s[:merchant_id]).basic_info,
                amount: r[:royalty_fee],
                transfer_type: 'refund_auto_settle',
                voucher: s[:refund_order_id],
                remarks: 'refund_auto_settle',
                op_user_id: 1
              }
              tr = InternalTransfer.create!(doc)
              #转出金额
              BalanceAccount.log(
                biz_id:       tr.id,
                biz_type:     7,
                amount:       -tr.amount,
                trade_at:     tr.created_at,
                merchant_id:  tr[:payer_merchant_id],
                account_type: get_account_type,
                trans_out:    (yz_bill? ? tr[:payer_merchant_id] : nil)
              )
              # 转入金额
              BalanceAccount.log(
                biz_id:       tr.id,
                biz_type:     7,
                amount:       tr.amount,
                trade_at:     tr.created_at,
                merchant_id:  tr[:payee_merchant_id],
                account_type: get_account_type
              )
              tr.update status: true
            end
          end
        else
          # 20200305 add 分账部分退款
          refund_order[:refund_list].each do |r|
            next unless r[:refund_fee].to_i > 0
            next if r[:merchant_id] == s[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
            doc = {
              platform_merchant_id: s[:platform_merchant_id],
              payer_merchant_id: r[:merchant_id],
              payee_merchant_id: s[:merchant_id],
              payer_merchant_info: Merchant.find(r[:merchant_id]).basic_info,
              payee_merchant_info: Merchant.find(s[:merchant_id]).basic_info,
              amount: r[:refund_fee],
              transfer_type: 'refund_auto_settle',
              voucher: s[:refund_order_id],
              remarks: 'refund_auto_settle',
              op_user_id: 1
            }
            tr = InternalTransfer.create!(doc)
            #转出金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     7,
              amount:       -tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payer_merchant_id],
              account_type: get_account_type,
              trans_out:    (yz_bill? ? tr[:payer_merchant_id] : nil)
            )
            # 转入金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     7,
              amount:       tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payee_merchant_id],
              account_type: get_account_type
            )
            tr.update status: true
          end
        end
        BalanceAccount.log(
          biz_id:       s[:refund_order_id],
          biz_type:     3,
          amount:       -s.refund_fee,
          trade_at:     s.trade_at,
          merchant_id:  s[:merchant_id],
          account_type: get_account_type
        )
        BalanceAccount.log(
          biz_id:       s[:refund_order_id],
          biz_type:     4,
          amount:       -s[:trade_fee],
          trade_at:     s.trade_at,
          merchant_id:  s[:merchant_id],
          account_type: get_account_type
        )
      end

      # if s[:settle_method].nil? || s[:settle_method] == 1
      #   # 为空或者1是第三方结算
      #   if trade_state == 0
      #     BalanceAccount.log(
      #       biz_id:       s[:pay_order_id],
      #       biz_type:     1,
      #       amount:       s.total_fee,
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: 1
      #     )
      #     BalanceAccount.log(
      #       biz_id:       s[:pay_order_id],
      #       biz_type:     2,
      #       amount:       -s[:trade_fee],
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: 1
      #     )
      #   elsif trade_state == 1
      #     BalanceAccount.log(
      #       biz_id:       s[:refund_order_id],
      #       biz_type:     3,
      #       amount:       -s.refund_fee,
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: 1
      #     )
      #     BalanceAccount.log(
      #       biz_id:       s[:refund_order_id],
      #       biz_type:     4,
      #       amount:       -s[:trade_fee],
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: 1
      #     )
      #   end
      # elsif s[:settle_method] == 2
      #   # 2是自动结算
      #   # 需要取分账参数，进行自动分账
      #   if trade_state == 0
      #     BalanceAccount.log(
      #       biz_id:       s[:pay_order_id],
      #       biz_type:     1,
      #       amount:       s.total_fee,
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type]
      #     )
      #     BalanceAccount.log(
      #       biz_id:       s[:pay_order_id],
      #       biz_type:     2,
      #       amount:       -s[:trade_fee],
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type]
      #     )
      #     if s[:royalties]
      #       s[:royalties].each do |r|
      #         next unless r[:royalty_fee].to_i > 0
      #         doc = {
      #           platform_merchant_id: s[:platform_merchant_id],
      #           payer_merchant_id: s[:merchant_id],
      #           payee_merchant_id: r[:trans_in],
      #           payer_merchant_info: Merchant.find(s[:merchant_id]).basic_info,
      #           payee_merchant_info: Merchant.find(r[:trans_in]).basic_info,
      #           amount: r[:royalty_fee],
      #           transfer_type: 'auto_settle',
      #           voucher: s[:pay_order_id],
      #           remarks: 'auto_settle',
      #           op_user_id: 1
      #         }
      #         tr = InternalTransfer.create!(doc)
      #         #转出金额
      #         BalanceAccount.log(
      #           biz_id:       tr.id,
      #           biz_type:     7,
      #           amount:       -tr.amount,
      #           trade_at:     tr.created_at,
      #           merchant_id:  tr[:payer_merchant_id],
      #           account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type]
      #         )
      #         # 转入金额
      #         BalanceAccount.log(
      #           biz_id:       tr.id,
      #           biz_type:     7,
      #           amount:       tr.amount,
      #           trade_at:     tr.created_at,
      #           merchant_id:  tr[:payee_merchant_id],
      #           account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type],
      #           trans_out:    (yz_bill? ? tr[:payer_merchant_id] : nil)
      #         )
      #         tr.update status: true
      #       end
      #     end
      #   elsif trade_state == 1
      #     # 必须要全额退款
      #     # 这里分账的退回，是按照全额来退的，会对不上
      #     if s[:royalties]
      #       s[:royalties].each do |r|
      #         next unless r[:royalty_fee].to_i > 0
      #         doc = {
      #           platform_merchant_id: s[:platform_merchant_id],
      #           payer_merchant_id: r[:trans_in],
      #           payee_merchant_id: s[:merchant_id],
      #           payer_merchant_info: Merchant.find(r[:trans_in]).basic_info,
      #           payee_merchant_info: Merchant.find(s[:merchant_id]).basic_info,
      #           amount: r[:royalty_fee],
      #           transfer_type: 'refund_auto_settle',
      #           voucher: s[:refund_order_id],
      #           remarks: 'refund_auto_settle',
      #           op_user_id: 1
      #         }
      #         tr = InternalTransfer.create!(doc)
      #         #转出金额
      #         BalanceAccount.log(
      #           biz_id:       tr.id,
      #           biz_type:     7,
      #           amount:       -tr.amount,
      #           trade_at:     tr.created_at,
      #           merchant_id:  tr[:payer_merchant_id],
      #           account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type],
      #           trans_out:    (yz_bill? ? tr[:payer_merchant_id] : nil)
      #         )
      #         # 转入金额
      #         BalanceAccount.log(
      #           biz_id:       tr.id,
      #           biz_type:     7,
      #           amount:       tr.amount,
      #           trade_at:     tr.created_at,
      #           merchant_id:  tr[:payee_merchant_id],
      #           account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type]
      #         )
      #         tr.update status: true
      #       end
      #     end
      #     BalanceAccount.log(
      #       biz_id:       s[:refund_order_id],
      #       biz_type:     3,
      #       amount:       -s.refund_fee,
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type]
      #     )
      #     BalanceAccount.log(
      #       biz_id:       s[:refund_order_id],
      #       biz_type:     4,
      #       amount:       -s[:trade_fee],
      #       trade_at:     s.trade_at,
      #       merchant_id:  s[:merchant_id],
      #       account_type: AUTO_SETTLE_ACCOUNT_TYPE[s._type]
      #     )
      #   end
      # elsif s[:settle_method] == 3
      #   # 3是手动结算
      # end
    end


    class Wechat < self
      def trade_state=(v)
        self[:trade_state] = Response::TRADE_STATE[v]
      end

      def refund_status=(v)
        self[:refund_status] = RefundOrder::STATUS[v]
      end

      # def merchant_id
      #   pooul_bill[:merchant_id]
      # end
    end

    class Alipay < self
      def business_type=(v)
        self[:trade_state] = Response::TRADE_STATE[v]
      end
    end

    class Ccb < self
    end

    class Cmbc < self
    end

    class Zf < self
    end

    class Zt < self
    end

    class Yz < self
    end

    class Tl < self
    end

    class Ztfz < self
    end

    class Ztfzout < self
    end

    class Hicard < self
    end

    class Jl < self
    end

    class Zhifu < self
    end

    class Ddy < self
    end

    class Gzjszx < self
    end

    class Snb < self
    end

    class Wqf < self
    end
  end
end
