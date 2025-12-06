require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

w_date = Date.yesterday
# 微信
begin
  Debug.log(title: 'pull_bills_wechat_step_1')
  UpstreamDailyBill::Wechat.download(w_date)
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_wechat_step_2')
  UpstreamDailyBill::Wechat.wirte_pooul_bill(w_date)
  Debug.log(title: 'pull_bills_wechat_step_3')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'wechat')
end
# 支付宝
begin
  Debug.log(title: 'pull_bills_alipay_step_1')
  UpstreamDailyBill::Alipay.download(w_date)
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_alipay_step_2')
  UpstreamDailyBill::Alipay.wirte_pooul_bill(w_date)
  Debug.log(title: 'pull_bills_alipay_step_3')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'alipay')
end
# 通联
begin
  Debug.log(title: 'pull_bills_tl_step_1')
  UpstreamDailyBill::Tl.download(w_date)
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_tl_step_2')
  UpstreamDailyBill::Tl.wirte_pooul_bill(w_date)
  Debug.log(title: 'pull_bills_tl_step_3')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'tl')
end
# 智付
begin
  Debug.log(title: 'pull_bills_zhifu_step_1')
  UpstreamDailyBill::Zhifu.download(w_date)
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_zhifu_step_2')
  UpstreamDailyBill::Zhifu.wirte_pooul_bill(w_date)
  Debug.log(title: 'pull_bills_zhifu_step_3')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'zhifu')
end
# 建行
begin
  Debug.log(title: 'pull_bills_ccb_step_1')
  UpstreamDailyBill::Ccb.wirte_bill(w_date)
  Debug.log(title: 'pull_bills_ccb_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'ccb')
end
# 民生小微
begin
  Debug.log(title: 'pull_bills_cmbc_step_1')
  UpstreamDailyBill::Cmbc.wirte_bill(w_date)
  Debug.log(title: 'pull_bills_cmbc_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'cmbc')
end
# 中付
begin
  Debug.log(title: 'pull_bills_zf_step_1')
  UpstreamDailyBill::Zf.wirte_bill(w_date)
  Debug.log(title: 'pull_bills_zf_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'zf')
end
# 中投
begin
  Debug.log(title: 'pull_bills_zt_step_1')
  UpstreamDailyBill::Zt.wirte_bill(w_date)
  Debug.log(title: 'pull_bills_zt_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'zt')
end
# 汇卡
begin
  Debug.log(title: 'pull_bills_hicard_step_1')
  UpstreamDailyBill::Hicard.wirte_bill(w_date)
  Debug.log(title: 'pull_bills_hicard_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'hicard')
end
# 微企付
begin
  Debug.log(title: 'pull_bills_wqf_step_1')
  UpstreamDailyBill::Wqf.wirte_bill(w_date)
  Debug.log(title: 'pull_bills_wqf_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'wqf')
end
# 制作对账单
begin
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_make_bills_step_1')
  PooulDailyBillSummary.make_bills(w_date)
  Debug.log(title: 'pull_bills_make_bills_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_error', err_type: 'make_bills')
end





# begin
#   Debug.log(title: 'pull_bills_step_1')
#   UpstreamDailyBill.pull
#   Debug.log(title: 'pull_bills_step_2')
#   UpstreamDailyBill.make
#   Debug.log(title: 'pull_bills_step_3')
# rescue Exception => e
#   Debug.log_ex($!, title: 'pull_bills_error')
#   raise
# end

# JASON_ENV="development" ruby pull_bills.rb
# 55 9 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby pull_bills.rb'
# JASON_ENV="production" ruby pull_bills.rb
# 45 9 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby pull_bills.rb'
