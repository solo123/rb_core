require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

begin
  Debug.log(title: 'ddy_pull_bills_step_1')
  UpstreamDailyBill.ddy_pull
  Debug.log(title: 'ddy_pull_bills_step_2')
  UpstreamDailyBill.ddy_make
  Debug.log(title: 'ddy_pull_bills_step_3')
rescue Exception => e
  Debug.log_ex($!, title: 'ddy_pull_bills_error')
  raise
end

# JASON_ENV="development" ruby ddy_pull_bills.rb
# 10 12 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby ddy_pull_bills.rb'
# JASON_ENV="production" ruby ddy_pull_bills.rb
# 00 12 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby ddy_pull_bills.rb'
