require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

T = Time.now
puts T
Ti = T.to_i
TS = []

def check_time x = 'default'
  t = Time.now
  if (t.to_i - Ti) % 10 == 0 && !(TS.include?(t.strftime('%F %T')))
    TS << t.strftime('%F %T')
    puts x + ' => ' + Time.now.strftime('%F %T')
  end
end

def punish_credit_orders(pm_id)
  if pm_id.blank?
    CreditOrder.where(status: -1, :expire_at.lt => Date.current).each do |co|
      co.punish_and_break
    end
  else
    CreditOrder.where(status: -1, :expire_at.lt => Date.current, platform_merchant_id: pm_id).each do |co|
      co.punish_and_break
    end
  end
end

begin
  Ns::Order::DAY_SUM = {}
  pm_id = ENV.fetch('pm_id', '')
  punish_credit_orders(pm_id)
rescue Exception => e
  Debug.log_ex($!, title: 'punish_credit_orders_err')
  raise
end

# JASON_ENV="development" ruby punish_credit_orders.rb
# 01 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby punish_credit_orders.rb'
# JASON_ENV="production" ruby punish_credit_orders.rb
# 01 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby punish_credit_orders.rb'
