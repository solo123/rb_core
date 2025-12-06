#frozen_string_literal: true

module Ns
  class Url_Cms_RoyaltyParams < AppBase

    before do
      login_required!
      halt_err :not_platform unless curr_merchant.platform_merchant?
    end

    # 修改
    put '/?' do
      halt_err :royalty_params_err if @t[:royalty_params].select{ |r| r[:is_originator] == true }.length > 1
      halt_err :royalty_params_err if @t[:royalty_params].select{ |r| r[:is_trade_fee] == true }.length > 1

      RoyaltyParam.where(biz_id: params[:pay_order_id], status: 1, source: 3).destroy_all
      @t[:royalty_params].each { |r| RoyaltyParam.create!(r.merge(biz_id: params[:pay_order_id])) }

      halt_ok
    end

    # 确认-分账
    post '/confirm/split' do
      po = PayOrder.find(params[:pay_order_id])
      halt_err :not_manually_settle unless po[:manually_settle] # 除非是手动结算，否则抛错
      halt_err :already_settle if po[:settle_status] # 如果是已结算或者已退款状态，抛错
      # 记账
      BalanceAccount.log(
        biz_id:       po.id,
        biz_type:     1,
        amount:       po.total_fee,
        trade_at:     po.updated_at,
        merchant_id:  po[:merchant_id],
        account_type: 2, # 目前只支持云卓备付金2
      )
      BalanceAccount.log(
        biz_id:       po.id,
        biz_type:     2,
        amount:       -po[:trade_fee],
        trade_at:     po.updated_at,
        merchant_id:  po[:merchant_id],
        account_type: 2, # 目前只支持云卓备付金2
      )
      # 分账手续费
      split_fee = calc_trade_fee(po.total_fee, po.pay_route[:split_rate])
      BalanceAccount.log(
        biz_id:       po.id,
        biz_type:     12,
        amount:       -split_fee,
        trade_at:     po.updated_at,
        merchant_id:  po[:merchant_id],
        account_type: 2, # 目前只支持云卓备付金2
      )
      royalties = RoyaltyParam.where(biz_id: po.id).all
      if royalties.present?
        royalties.each do |r|
          next unless r[:royalty_fee].to_i > 0
          next if r[:trans_in] == po[:merchant_id] # 如果转入转出方都是自己，不需要做内部转账
          # 医美这个项目中，分账发起对象就是pay_order的merchant_id，所以最后剩下的就是他的
          doc = {
            platform_merchant_id: po[:platform_merchant_id],
            payer_merchant_id: po[:merchant_id],
            payee_merchant_id: r[:trans_in],
            payer_merchant_info: Merchant.find(po[:merchant_id]).basic_info,
            payee_merchant_info: Merchant.find(r[:trans_in]).basic_info,
            amount: r[:royalty_fee],
            transfer_type: 'manually_settle',
            voucher: po.id,
            remarks: 'manually_settle',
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
            account_type: 2, # 目前只支持云卓备付金2
          )
          # 转入金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payee_merchant_id],
            account_type: 2, # 目前只支持云卓备付金2
            trans_out:    tr[:payer_merchant_id]
          )
          tr.update status: true
        end
      end
      # 更改pay_order状态
      po.update(settle_status: 1)
      # royalty_params状态改已结算
      RoyaltyParam.where(biz_id: po.id).update_all(status: 2)

      halt_ok
    end

    # 确认-不分账
    post '/confirm/common' do
      po = PayOrder.find(params[:pay_order_id])
      halt_err :not_manually_settle unless po[:manually_settle] # 除非是手动结算，否则抛错
      halt_err :already_settle if po[:settle_status] # 如果是已结算或者已退款状态，抛错
      # 记账
      BalanceAccount.log(
        biz_id:       po.id,
        biz_type:     1,
        amount:       po.total_fee,
        trade_at:     po.updated_at,
        merchant_id:  po[:merchant_id],
        account_type: 2, # 目前只支持云卓备付金2
      )
      BalanceAccount.log(
        biz_id:       po.id,
        biz_type:     2,
        amount:       -po[:trade_fee],
        trade_at:     po.updated_at,
        merchant_id:  po[:merchant_id],
        account_type: 2, # 目前只支持云卓备付金2
      )
      # 更改状态
      po.update(settle_status: 2)
      # 删除royalty_params
      RoyaltyParam.where(biz_id: po.id).destroy

      halt_ok
    end

    post '/refund/sign' do
      po = PayOrder.find(params[:pay_order_id])
      halt_err :not_manually_settle unless po[:manually_settle] # 除非是手动结算，否则抛错
      # halt_err :already_settle if po[:settle_status] # 已结算状态也可以标记已退款

      # 如果是已分账的情况，则不删，否则就删掉分账信息
      RoyaltyParam.where(biz_id: po.id).destroy unless po[:settle_status] == 1
      # 更改状态
      po.update(settle_status: 3)

      halt_ok
    end

  end
end
