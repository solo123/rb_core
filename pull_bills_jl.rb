require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

w_date = Date.yesterday
# 嘉联对账单
begin
  Debug.log(title: 'pull_bills_jl_step_1')
  UpstreamDailyBill::Jl.download(w_date)
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_jl_step_2')
  UpstreamDailyBill::Jl.wirte_pooul_bill(w_date)
  Debug.log(title: 'pull_bills_jl_step_3')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_jl_error', err_type: 'jl')
end
# 制作对账单
begin
  sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
  Debug.log(title: 'pull_bills_jl_make_bills_step_1')
  PooulDailyBillSummary.make_bills(w_date)
  Debug.log(title: 'pull_bills_jl_make_bills_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'pull_bills_jl_error', err_type: 'make_bills')
end

# UpstreamDailyBill::Jl.download(w_date)
# UpstreamDailyBill::Jl.wirte_pooul_bill(w_date)
# PooulDailyBillSummary.make_bills(w_date)

# JASON_ENV="development" ruby pull_bills_jl.rb
# 00 11 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby pull_bills_jl.rb'
# JASON_ENV="production" ruby pull_bills_jl.rb
# 00 11 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby pull_bills_jl.rb'
