require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

conds = [
  { expire_at: Date.current + 3.days },
  { expire_at: Date.current + 2.days },
  { expire_at: Date.current + 1.days },
  { expire_at: Date.current },
  { :expire_at.lt => Date.current },
]
i = 0
CreditOrder.where(status: -1).or(*conds).each do |co|
  config = co.merchant.platform_merchant.merchant_config
  if config.try(:new_sms)
    # 新的短信模块
    if co.merchant.owner[:mobile].present?
      SmsJob.make_job(mobile: co.merchant.owner[:mobile], sms_type: 2, merchant_id: co.merchant.id, co_id: co.id)
    end
  else
    # 老的短信模块
    warn_days = config.try(:warn_days).to_a
    warn_times = config.try(:warn_times).to_a
    now = Time.current.strftime('%H').to_i > 12 ? 16 : 10
    if (warn_days.include?((co.expire_at - Date.current).to_i) || (warn_days.include?(10000) && (co.expire_at - Date.current).to_i < 0)) && warn_times.include?(now)
      co.notice
    end
  end
end

# 00 10,16 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby query_credit_orders.rb'
# 00 10,16 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby query_credit_orders.rb'
