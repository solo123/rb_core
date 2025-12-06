# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_V2 < AppBase

    before do
      nojwt = params.key?(:nojwt)# && MyEnv.development? #仅用于调试阶段
      @m = Merchant.enabled.find params[:merchant_id]
      @t = nojwt ? get_body_json! : JSON::JWT.decode(get_body_raw, params.key?(:internal) ? InternalRsaPublicKey : @m.get_public_key)
    end

    # ?merchant_id=***
    # {
    #     "payer_merchant_id"
    #     "payee_merchant_id"
    #     "amount":  #转账金额
    #     "trade_fee" #转账手续费
    #     "transfer_type": #划账业务类型
    #     "voucher": 转账凭证
    #     "remarks" #备注
    # }
    post '/internal_transfers' do
      #privs_required! @t[:payer_merchant_id], 'Bill/tr'
      halt_err :only_internal_transfer_allowed unless @t.values_at(:payer_merchant_id, :payee_merchant_id).to_set <= @m.internal_ids.to_set
      halt_err :transfer_to_self_disallowed if @t[:payer_merchant_id] == @t[:payee_merchant_id]

      @t[:account_type] ||= 1
      payer = Merchant.find @t[:payer_merchant_id]
      if !payer.arrears && @t[:amount].to_i + @t[:trade_fee].to_i > payer.balance(@t[:account_type])
        halt_err :arrears_limited
      end

      doc = {
        platform_merchant_id: @m.id,
        payer_merchant_info: payer.basic_info,
        payee_merchant_info: Merchant.find(@t[:payee_merchant_id]).basic_info
      }
      tr = InternalTransfer.create! @t.merge(doc)  #用平台商户的证书，所以，@m是平台商户
      #fixme: 并发，金额差异！需要锁。

      #转出金额
      BalanceAccount.log(
        biz_id:      tr.id,
        biz_type:    7,
        amount:      -tr.amount,
        trade_at:    tr.created_at,
        merchant_id: @t[:payer_merchant_id],
        account_type: @t[:account_type]
      )

      # 转入金额
      BalanceAccount.log(
        biz_id:      tr.id,
        biz_type:    7,
        amount:      tr.amount,
        trade_at:    tr.created_at,
        merchant_id: @t[:payee_merchant_id],
        account_type: @t[:account_type]
      )

      tr.update status: true
      halt_ok
    end

    # 20220108 为正新会员出一个调账接口，多做一些控制，弃用
    post '/zx_internal_transfers' do
      halt_err :only_internal_transfer_allowed unless @t.values_at(:payer_merchant_id, :payee_merchant_id).to_set <= @m.internal_ids.to_set
      halt_err :transfer_to_self_disallowed if @t[:payer_merchant_id] == @t[:payee_merchant_id]

      payer = Merchant.find @t[:payer_merchant_id]
      halt_err :payer_isnot_member if payer[:business_type] != 5
      payee = Merchant.find @t[:payee_merchant_id]
      halt_err :payee_isnot_dealer if payee[:business_type] != false

      @t[:account_type] = 1
      if !payer.arrears && @t[:amount].to_i + @t[:trade_fee].to_i > payer.balance(@t[:account_type])
        halt_err :arrears_limited
      end

      doc = {
        platform_merchant_id: @m.id,
        payer_merchant_info: payer.basic_info,
        payee_merchant_info: Merchant.find(@t[:payee_merchant_id]).basic_info
      }

      d = AppLock.mutex('ZxInternalTransfers/%s' % payer.id) do
        sleep(0.1) # 延迟查，避免主从问题，导致付款人的余额不准
        next if !payer.arrears && @t[:amount].to_i + @t[:trade_fee].to_i > payer.reload.balance(@t[:account_type])
        tr = InternalTransfer.create! @t.merge(doc)  #用平台商户的证书，所以，@m是平台商户
        #fixme: 并发，金额差异！需要锁。
        #转出金额
        BalanceAccount.log(
          biz_id:      tr.id,
          biz_type:    7,
          amount:      -tr.amount,
          trade_at:    tr.created_at,
          merchant_id: @t[:payer_merchant_id],
          account_type: @t[:account_type]
        )
        # 转入金额
        BalanceAccount.log(
          biz_id:      tr.id,
          biz_type:    7,
          amount:      tr.amount,
          trade_at:    tr.created_at,
          merchant_id: @t[:payee_merchant_id],
          account_type: @t[:account_type]
        )
        tr.update status: true
        tr
      end

      halt_err :internal_transfer_ex if d.nil?

      code_key = d.status ? 'success' : 'internal_transfer_fail'
      halt_ok code_key
    end

    # 20220314 正新充值
    post '/zx_recharge' do
      halt_err :only_internal_transfer_allowed unless @t[:merchant_id].in?(@m.internal_ids)
      m = Merchant.find @t.delete(:merchant_id)
      # 必须是会员才可以调用此接口
      halt_err :merchant_business_type_err if m[:business_type] != 5

      d = AppLock.mutex('ZxRecharge/%s' % m.id) do
        trs = []
        @t[:trans].each do |t|
          t[:transfer_type] = 'zx_recharge'
          doc = {
            platform_merchant_id: @m.id,
            payee_merchant_id: m.id,
            payee_merchant_info: m.basic_info,
            payer_merchant_info: {},
          }
          tr = InternalTransfer.create! t.merge(doc)
          # 转入金额
          BalanceAccount.log(
            biz_id:      tr.id,
            biz_type:    15,
            amount:      tr.amount,
            trade_at:    tr.created_at,
            merchant_id: doc[:payee_merchant_id],
            account_type: t[:account_type]
          )
          tr.update status: true
          trs << tr
        end
        trs
      end

      halt_err :zx_recharge_mutex if d.nil?
      halt_ok data: d
    end

    # 20220314 正新退款
    post '/zx_refund' do
      halt_err :only_internal_transfer_allowed unless @t[:merchant_id].in?(@m.internal_ids)
      m = Merchant.find @t.delete(:merchant_id)
      # 必须是会员才可以调用此接口
      halt_err :merchant_business_type_err if m[:business_type] != 5

      d = AppLock.mutex('ZxRefund/%s' % m.id) do
        trs = []
        @t[:trans].each do |t|
          t[:transfer_type] = 'zx_refund'
          doc = {
            platform_merchant_id: @m.id,
            payer_merchant_id: m.id,
            payer_merchant_info: m.basic_info,
            payee_merchant_info: {},
          }
          tr = InternalTransfer.create! t.merge(doc)
          # 转入金额
          BalanceAccount.log(
            biz_id:      tr.id,
            biz_type:    16,
            amount:      -tr.amount,
            trade_at:    tr.created_at,
            merchant_id: doc[:payer_merchant_id],
            account_type: t[:account_type]
          )
          tr.update status: true
          trs << tr
        end
        trs
      end

      halt_err :zx_recharge_mutex if d.nil?
      halt_ok data: d
    end

    # 20220314 正新消费，及消费退款。内部调账
    post '/zx_internal_transfers2' do
      halt_err :only_internal_transfer_allowed unless @t.values_at(:payer_merchant_id, :payee_merchant_id).to_set <= @m.internal_ids.to_set
      halt_err :transfer_to_self_disallowed if @t[:payer_merchant_id] == @t[:payee_merchant_id]

      payer = Merchant.find @t[:payer_merchant_id]
      payee = Merchant.find @t[:payee_merchant_id]
      # 必须是会员和门店之间互转
      unless (payer[:business_type] == 5 && payee[:business_type] == false) || (payer[:business_type] == false && payee[:business_type] == 5)
        halt_err :merchant_business_type_err
      end
      # 提前校验一波余额是否够
      @t[:trans].each do |t|
        if !payer.arrears && t[:amount].to_i + t[:trade_fee].to_i > payer.balance(t[:account_type])
          halt_err :arrears_limited
        end
      end

      doc = {
        platform_merchant_id: @m.id,
        payer_merchant_id: payer.id,
        payer_merchant_info: payer.basic_info,
        payee_merchant_id: payee.id,
        payee_merchant_info: payee.basic_info,
      }

      d = AppLock.mutex('ZxInternalTransfers2/%s' % payer.id) do
        sleep(0.1) # 延迟查，避免主从问题，导致付款人的余额不准
        trs = []
        @t[:trans].each do |t|
          next if !payer.arrears && t[:amount].to_i + t[:trade_fee].to_i > payer.reload.balance(t[:account_type])
          t[:transfer_type] = (payer[:business_type] == 5 ? 'zx_consume' : 'zx_consume_refund')
          tr = InternalTransfer.create! t.merge(doc)
          #转出金额
          BalanceAccount.log(
            biz_id:      tr.id,
            biz_type:    7,
            amount:      -tr.amount,
            trade_at:    tr.created_at,
            merchant_id: @t[:payer_merchant_id],
            account_type: t[:account_type]
          )
          # 转入金额
          BalanceAccount.log(
            biz_id:      tr.id,
            biz_type:    7,
            amount:      tr.amount,
            trade_at:    tr.created_at,
            merchant_id: @t[:payee_merchant_id],
            account_type: t[:account_type]
          )
          tr.update status: true
          trs << tr
        end
        trs
      end

      halt_err :zx_internal_transfers2_mutex if d.nil?
      halt_ok data: d
    end

    # 为超处理分账的特殊情况
    post '/wc_internal_transfers' do
      #privs_required! @t[:payer_merchant_id], 'Bill/tr'
      # unless @t.values_at(:payer_merchant_id, :payee_merchant_id).to_set <= @m.internal_ids.to_set
      #   mch = Merchant.find(@t[:payee_merchant_id])
      #   mc = MerchantConfig.where(auth_deduct_target: mch.id).first || MerchantConfig.where(auth_deduct_target: mch.try(:platform_merchant_id)).first
      #   if mc.merchant_id.in?(@m.internal_ids)
      #     @t[:payee_merchant_id] = mc.merchant_id
      #   else
      #     halt_err :only_internal_transfer_allowed
      #   end
      # end
      halt_err :only_internal_transfer_allowed unless @t.values_at(:payer_merchant_id, :payee_merchant_id).to_set <= @m.internal_ids.to_set
      halt_err :transfer_to_self_disallowed if @t[:payer_merchant_id] == @t[:payee_merchant_id]

      @t[:account_type] ||= 1
      payer = Merchant.find @t[:payer_merchant_id]
      if !payer.arrears && @t[:amount].to_i + @t[:trade_fee].to_i > payer.balance(@t[:account_type])
        halt_err :arrears_limited
      end

      doc = {
        platform_merchant_id: @m.id,
        payer_merchant_info: payer.basic_info,
        payee_merchant_info: Merchant.find(@t[:payee_merchant_id]).basic_info
      }
      tr = InternalTransfer.create! @t.merge(doc)  #用平台商户的证书，所以，@m是平台商户
      #fixme: 并发，金额差异！需要锁。

      #转出金额
      BalanceAccount.log(
        biz_id:      tr.id,
        biz_type:    7,
        amount:      -tr.amount,
        trade_at:    tr.created_at,
        merchant_id: @t[:payer_merchant_id],
        account_type: @t[:account_type]
      )

      # 转入金额
      BalanceAccount.log(
        biz_id:      tr.id,
        biz_type:    7,
        amount:      tr.amount,
        trade_at:    tr.created_at,
        merchant_id: @t[:payee_merchant_id],
        account_type: @t[:account_type]
      )

      tr.update status: true
      halt_ok
    end

    # 自主入账
    post '/transfers_in' do
      halt_err :only_internal_transfer_allowed unless @t[:merchant_id].in?(@m.internal_ids)
      @t[:account_type] ||= 1
      m = Merchant.find @t.delete(:merchant_id)

      doc = {
        platform_merchant_id: @m.id,
        payee_merchant_id: m.id,
        payer_merchant_info: {},
        payee_merchant_info: m.basic_info
      }
      tr = InternalTransfer.create! @t.merge(doc)  #用平台商户的证书，所以，@m是平台商户
      #fixme: 并发，金额差异！需要锁。

      # 转入金额
      BalanceAccount.log(
        biz_id:      tr.id,
        biz_type:    15,
        amount:      tr.amount,
        trade_at:    tr.created_at,
        merchant_id: doc[:payee_merchant_id],
        account_type: @t[:account_type]
      )

      tr.update status: true
      halt_ok data: tr
    end

    # 自主出账
    post '/transfers_out' do
      halt_err :only_internal_transfer_allowed unless @t[:merchant_id].in?(@m.internal_ids)
      @t[:account_type] ||= 1
      m = Merchant.find @t.delete(:merchant_id)
      if !m.arrears && @t[:amount].to_i + @t[:trade_fee].to_i > m.balance(@t[:account_type])
        halt_err :arrears_limited
      end

      doc = {
        platform_merchant_id: @m.id,
        payer_merchant_id: m.id,
        payer_merchant_info: m.basic_info,
        payee_merchant_info: {}
      }
      tr = InternalTransfer.create! @t.merge(doc)  #用平台商户的证书，所以，@m是平台商户
      #fixme: 并发，金额差异！需要锁。

      # 转出金额
      BalanceAccount.log(
        biz_id:      tr.id,
        biz_type:    16,
        amount:      -tr.amount,
        trade_at:    tr.created_at,
        merchant_id: doc[:payer_merchant_id],
        account_type: @t[:account_type]
      )

      tr.update status: true
      halt_ok data: tr
    end

    # 发起提现
    # ?merchant_id
    # {
    #     "mch_withdraw_id": #商户发起提现的单号，需保证每一个merchant_id唯一
    #     "withdraw_type": # 1. 为提现到绑定银行卡，
    #     "bank_card_id": 提现的银行卡ID，
    #     "local_flag": #提现所采取的汇路，参考民生的数字 0:本地；1：异地；2:小额;3大额;4:上海同城; 5:网银互联; 6:北京同城
    #     "amount":  #提现金额
    #     "trade_fee" #提现手续费
    #     "voucher": 提现凭证
    #     "remarks" #备注
    #     "op_user_id":""#操作员编号
    # }
    post '/withdraw' do
      @t[:withdraw_type] ||= 1 # 如果没有传，默认给1
      ba_doc = { merchant_id: @m.id, account_type: @t[:withdraw_type] }
      ba_doc.merge!({ trans_out: @t[:trans_out] }) if @t[:trans_out]
      ba_doc[:account_type] = 3 if @t[:withdraw_type].to_i == 22 # 中投分账代付要从中投分账出金
      ba = BalanceAccount.where(ba_doc).first
      unless ba.try(:allow_withdraw)
        halt_err :not_allow_withdraw
      end
      pm_id = @m.platform_merchant? ? @m.id : @m[:platform_merchant_id]
      # 先计算手续费
      if @t[:withdraw_type].in?([3, 15, 22, 40])
        q = { withdraw_type: @t[:withdraw_type], merchant_id: @m.id }
        wr = WithdrawRoute.enabled.where(q).sample
        # 20200827 add 中投代付时，如果入驻没有配置，则去找平台的提现路由
        if @t[:withdraw_type].to_i.in?([15, 22]) && wr.blank?
          q = { withdraw_type: @t[:withdraw_type], merchant_id: pm_id }
          wr = WithdrawRoute.enabled.where(q).sample
        end
        halt_err :no_withdraw_route if wr.blank?
        @t[:withdraw_route_id] = wr.id
        @t[:trade_fee] = wr.is_percent ? calc_trade_fee(amount, wr.withdraw_fee) : wr.withdraw_fee.to_i
      end

      # 中投分账代付要从中投分账出金
      wt = @t[:withdraw_type].to_i == 22 ? 3 : @t[:withdraw_type].to_i
      if @t[:amount].to_i + @t[:trade_fee].to_i > @m.balance(wt) - ba.try(:withdraw_limit).to_i
        halt_err :arrears_limited
      end

      d = AppLock.mutex('Withdraw/%s' % @m.id) do
        next if @t[:amount].to_i + @t[:trade_fee].to_i > @m.reload.balance(wt)
        w = Withdraw.create @t + { merchant_id: @m.id, platform_merchant_id: pm_id }
        w.commit
        w
      end

      halt_err :withdraw_ex if d.nil?

      code_key = d.status == 1 ? 'success' : 'withdraw_fail'
      halt_ok code_key, msg: d[:status_info], data: d.slice(:_id, :mch_withdraw_id, :amount, :bank_card_id, :debug_cmbc)
      # halt_ok code_key, data: d.slice(:_id, :mch_withdraw_id, :amount, :bank_card_id, :status, :debug_cmbc)
    end

    # 客户调用提现查询接口查询提现状态
    # ?merchant_id
    # {
    #     "mch_withdraw_id"
    # }
    post '/withdraw/queries' do
      qdoc = @t + {merchant_id: @m.id}
      w = Withdraw.find_by(qdoc)
      w.query
      # halt_ok data: w.slice(:_id, :mch_withdraw_id, :amount, :bank_card_id, :status, :debug_cmbc)
      halt_ok msg: w[:status_info], data: w.slice(:_id, :mch_withdraw_id, :amount, :bank_card_id, :status, :debug_cmbc)
      # halt_ok data: w.slice(:_id, :mch_withdraw_id, :amount, :bank_card_id, :status, :debug_cmbc)
    end

    # 授权收款功能
    # post '/auth_deduct' do
    #   unless @m.merchant_config.auth_deduct
    #     halt_err :not_allow_deduct
    #   end

    #   @t[:deduct_type] ||= 1
    #   target_m = Merchant.find(@m.merchant_config.auth_deduct_target)
    #   if @t[:amount].to_i > target_m.balance(@t[:deduct_type]) && !target_m.arrears
    #     halt_err :arrears_limited
    #   end

    #   d = AppLock.mutex('AuthDeduct/%s' % @m.id) do
    #     next if @t[:amount].to_i > target_m.reload.balance(@t[:deduct_type]) && !target_m.arrears
    #     ad = AuthDeduct.create @t + {
    #       merchant_id: @m.id,
    #       deduct_type: @t[:deduct_type],
    #       platform_merchant_id: @m.platform_merchant_id,
    #       target_merchant_id: target_m.id,
    #       target_bank_id: @m.bank_cards.desc(:priority).first.id
    #     }
    #     ad.commit_deduct_to_cmbc
    #     ad
    #   end

    #   halt_err :auth_deduct_ex if d.nil?

    #   code_key = d.status == 2 ? 'success' : 'auth_deduct_fail'
    #   halt_ok code_key, msg: d[:status_info], data: d.slice(:_id, :mch_deduct_id, :amount, :target_bank_id, :debug_cmbc)
    # end

  end
end
