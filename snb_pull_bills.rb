require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

w_date = ENV.fetch('wDate', nil)&.to_date || Date.yesterday

begin
  Debug.log(title: 'snb_pull_bills_step_1')
  UpstreamDailyBill.snb_make(w_date)
  Debug.log(title: 'snb_pull_bills_step_2')
rescue Exception => e
  Debug.log_ex($!, title: 'snb_pull_bills_error')
  raise
end

# PooulDailyBillSummary.make_bills(w_date)

# JASON_ENV="development" ruby snb_pull_bills.rb
# 0 9 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby snb_pull_bills.rb'
# JASON_ENV="production" ruby snb_pull_bills.rb
# 0 9 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby snb_pull_bills.rb'
