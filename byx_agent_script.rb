require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

# 百业兴新平台商户id
pm_id = '9721165709877950'
w_date = Date.current
dt_rng = w_date.all_day

begin
  InternalTransfer.where(
    created_at: dt_rng,
    status: true,
    platform_merchant_id: pm_id,
    payee_merchant_id: pm_id,
    transfer_type: 'auto_settle',
    op_user_id: 1,
  ).each do |tr|
    po = PayOrder.find(tr.voucher)
    next if po.merchant.parent_id == pm_id # 如果父级就是平台商户，相当于自己转自己
    doc = {
      platform_merchant_id: pm_id,
      payer_merchant_id: pm_id,
      payee_merchant_id: po.merchant.parent_id,
      payer_merchant_info: Merchant.find(pm_id).basic_info,
      payee_merchant_info: Merchant.find(po.merchant.parent_id).basic_info,
      amount: calc_trade_fee(po.total_fee, 100),
      transfer_type: 'agent_auto_settle',
      voucher: po.id,
      remarks: 'agent_auto_settle',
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
      account_type: 1
    )
    # 转入金额
    BalanceAccount.log(
      biz_id:       tr.id,
      biz_type:     7,
      amount:       tr.amount,
      trade_at:     tr.created_at,
      merchant_id:  tr[:payee_merchant_id],
      account_type: 1
    )
    tr.update status: true
  end
rescue
  Debug.log_ex($!, title: 'byx_agent_script_error')
end

# JASON_ENV="development" ruby byx_agent_script.rb
# JASON_ENV="production" ruby byx_agent_script.rb
