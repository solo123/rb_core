require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

def make_log(w_date)
  s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) } }
  user_uniq = Hash.default_arr
  RequestLog.where(request_at: w_date.all_day).each do |rl|
    s[(rl[:platform_merchant_id] || 'other')]['total'][:pv_count] += 1
    s[(rl[:platform_merchant_id] || 'other')][(rl[:scene] || 'other')][:pv_count] += 1
    if rl[:user_id].present? && !user_uniq[(rl[:platform_merchant_id] || 'other')].include?(rl[:user_id])
      s[(rl[:platform_merchant_id] || 'other')]['total'][:uv_count] += 1
      s[(rl[:platform_merchant_id] || 'other')][(rl[:scene] || 'other')][:uv_count] += 1
      user_uniq[(rl[:platform_merchant_id] || 'other')] << rl[:user_id]
    end
  end
  s.each do |k, v|
    RequestSummary.create!(w_date: w_date, platform_merchant_id: k, summary: v)
  end
end

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

w_date = ENV.fetch('w_date', nil)&.to_date || Date.yesterday

begin
  Debug.log(title: 'make_request_summary_log_start')
  make_log(w_date)
  Debug.log(title: 'make_request_summary_log_end')
rescue Exception => e
  Debug.log_ex($!, title: 'make_request_summary_log_error')
end

# JASON_ENV="development" ruby make_request_summary.rb
# 00 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby make_request_summary.rb'
# JASON_ENV="production" ruby make_request_summary.rb
# 00 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby make_request_summary.rb'
