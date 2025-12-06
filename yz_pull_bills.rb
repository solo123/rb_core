require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

def pull(w_date)
  UpstreamDailyBill.yz_pull(w_date)
  UpstreamDailyBill.yz_make(w_date)
end

def withdraw
  # 对账单处理完后，需要为 account_type 为 2 的账号提现，代付到银行卡
  BalanceAccount.where(account_type: 2, allow_withdraw: true, auto_withdraw: true).each do |ba|
    next unless ba.balance > 0
    m = ba.merchant
    wr_m = ba.try(:trans_out) ? Merchant.find(ba.try(:trans_out)) : m
    q = { withdraw_type: 2, merchant_id: wr_m.id }
    wr = WithdrawRoute.enabled.where(q).sample
    if wr.nil? && wr_m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
      q[:merchant_id] = wr_m[:platform_merchant_id]
      wr = WithdrawRoute.enabled.where(q).sample
    end
    next if wr.nil?
    # 固定金额好算。按比例时，外扣统一用这种方式来计算手续费。
    amount = wr.is_percent ? (ba.balance.to_d / (1.to_d + wr.withdraw_fee.to_d / 10000)).to_i : (ba.balance - wr.withdraw_fee)
    trade_fee = wr.is_percent ? (ba.balance - amount) : wr.withdraw_fee.to_i
    bk = m.bank_cards.desc(:priority).first
    next if amount <= 0
    next if bk.nil?
    doc = {
      mch_withdraw_id: nonce_str,
      withdraw_type: 2,
      withdraw_route_id: wr.id,
      bank_card_id: bk.id,
      amount: amount,
      trade_fee: trade_fee,
      voucher: 'auto_withdraw_to_bank_card',
      remarks: 'auto_withdraw_to_bank_card',
      trans_out: ba.try(:trans_out),
      op_user_id: 1
    }.compact
    d = AppLock.mutex('Withdraw/%s' % m.id) do
      next if doc[:amount].to_i + doc[:trade_fee].to_i > ba.balance
      w = Withdraw.create doc + { merchant_id: m.id, platform_merchant_id: (m[:platform_merchant_id] || m.id) }.compact
      w.commit
      w
    end
  end
end

w_date = Date.current
q = {
  year: w_date.year,
  month: w_date.month,
  day: w_date.day
}
yz_settle = Calendar.where(q).first.try(:yz_settle)
if yz_settle
  pull_sign = true
  w_date = w_date.yesterday
  pull(w_date)
  # 循环往前拉取对账单
  while pull_sign do
    q = {
      year: w_date.year,
      month: w_date.month,
      day: w_date.day
    }
    yz_settle = Calendar.where(q).first.try(:yz_settle)
    if yz_settle
      pull_sign = false
    else
      w_date = w_date.yesterday
      pull(w_date)
    end
  end
  withdraw
end

# JASON_ENV="development" ruby yz_pull_bills.rb
# 55 12 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby yz_pull_bills.rb'
# JASON_ENV="production" ruby yz_pull_bills.rb
# 45 12 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby yz_pull_bills.rb'
