require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

def pull(w_date)
  # 中投分账(外部)
  begin
    UpstreamDailyBill.ztfzout_pull(w_date)
    sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
    UpstreamDailyBill.ztfzout_make(w_date)
  rescue
    Pony.mail(
      :to      => 'gaobinghua@pooul.cn,zyq@pooul.cn,liuruiping@pooul.cn,zenghui@pooul.cn,zhangsimin@pooul.cn',
      :subject => "严重：环境: #{ MyEnv.config[:stage] }，中投分账外部，对账单拉取异常",
      :body    => "中投分账外部，对账单拉取异常，当前日期：#{ w_date.strftime('%F') }",
    )
    Debug.log(title: 'ztfzout_pull_bill_err', debug_doc: ex_debug_info($!))
  end
  # 中投分账
  begin
    UpstreamDailyBill.ztfz_pull(w_date)
    sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
    UpstreamDailyBill.ztfz_make(w_date)
  rescue
    Pony.mail(
      :to      => 'gaobinghua@pooul.cn,zyq@pooul.cn,liuruiping@pooul.cn,zenghui@pooul.cn,zhangsimin@pooul.cn',
      :subject => "严重：环境: #{ MyEnv.config[:stage] }，中投分账，对账单拉取异常",
      :body    => "中投分账，对账单拉取异常，当前日期：#{ w_date.strftime('%F') }",
    )
    Debug.log(title: 'ztfz_pull_bill_err', debug_doc: ex_debug_info($!))
  end
  # 制作对账单zip
  begin
    sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
    PooulDailyBillSummary.make_bills(w_date)
  rescue
    Pony.mail(
      :to      => 'gaobinghua@pooul.cn,zyq@pooul.cn,liuruiping@pooul.cn,zenghui@pooul.cn,zhangsimin@pooul.cn',
      :subject => "严重：环境: #{ MyEnv.config[:stage] }，中投分账与中投分账外部，对账单制作环节异常",
      :body    => "中投分账与中投分账外部，对账单制作环节异常，当前日期：#{ w_date.strftime('%F') }",
    )
    Debug.log(title: 'ztfzout_make_bills_err', debug_doc: ex_debug_info($!))
  end
end

def withdraw
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  # 对账单处理完后，需要为 account_type 为 3 的账号提现，代付到银行卡
  BalanceAccount.where(account_type: 3, allow_withdraw: true, auto_withdraw: true).each do |ba|
    begin
      next unless ba.balance > 0
      m = ba.merchant
      q = { withdraw_type: 3, merchant_id: m.id }
      wr = WithdrawRoute.enabled.where(q).sample
      if wr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
        q[:merchant_id] = m[:platform_merchant_id]
        wr = WithdrawRoute.enabled.where(q).sample
      end
      next if wr.nil?
      # 固定金额好算。按比例时，外扣统一用这种方式来计算手续费。
      amount = wr.is_percent ? (ba.balance.to_d / (1.to_d + wr.withdraw_fee.to_d / 10000)).to_i : (ba.balance - wr.withdraw_fee)
      trade_fee = wr.is_percent ? (ba.balance - amount) : wr.withdraw_fee.to_i
      # bk = m.bank_cards.desc(:priority).first
      # next if bk.nil?
      doc = {
        mch_withdraw_id: nonce_str,
        withdraw_type: 3,
        withdraw_route_id: wr.id,
        # bank_card_id: bk.id,
        amount: amount,
        trade_fee: trade_fee,
        voucher: 'auto_withdraw_to_bank_card',
        # remarks: 'auto_withdraw_to_bank_card',
        op_user_id: 1
      }.compact
      d = AppLock.mutex('Withdraw/%s' % m.id) do
        next if doc[:amount].to_i + doc[:trade_fee].to_i > ba.balance
        w = Withdraw.create doc + { merchant_id: m.id, platform_merchant_id: (m[:platform_merchant_id] || m.id) }.compact
        w.commit
        w
      end
    rescue
      Pony.mail(
        :to      => 'gaobinghua@pooul.cn,zyq@pooul.cn,liuruiping@pooul.cn,zenghui@pooul.cn,zhangsimin@pooul.cn',
        :subject => "严重：环境: #{ MyEnv.config[:stage] }，中投分账与中投分账外部，自动提现环节异常",
        :body    => "中投分账与中投分账外部，自动提现环节异常，balance_account_id: #{ ba.id }",
      )
      Debug.log(title: 'ztfzout_auto_withdraw_err', debug_doc: ex_debug_info($!))
    end
  end
end

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

w_date = ENV.fetch('wDate', nil)&.to_date || Date.current

Debug.log(title: 'ztfz_pull_bills_start')

q = {
  year: w_date.year,
  month: w_date.month,
  day: w_date.day
}
ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
if ztfz_settle
  pull_sign = true
  w_date = w_date.yesterday
  pull(w_date)
  withdraw
  # 循环往前拉取对账单
  while pull_sign do
    q = {
      year: w_date.year,
      month: w_date.month,
      day: w_date.day
    }
    ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
    if ztfz_settle
      pull_sign = false
    else
      w_date = w_date.yesterday
      pull(w_date)
      withdraw
    end
  end
  Debug.log(title: 'ztfz_pull_bills_end')
  # withdraw
  # Debug.log(title: 'ztfz_pull_bills_withdraw_end')
end

# JASON_ENV="development" ruby ztfz_pull_bills.rb
# 10 13 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby ztfz_pull_bills.rb'
# JASON_ENV="production" ruby ztfz_pull_bills.rb
# 00 13 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby ztfz_pull_bills.rb'
