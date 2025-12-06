require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

def make_summary(w_date)
  TenantMerchant.where(created_at: w_date.all_month).each do |m|
    # 日
    if m[:platform_merchant_id].present?
      ms = MerchantSummary.find_or_create_by!(merchant_id: m[:platform_merchant_id], w_date: m.created_at.strftime('%F'))
      doc = { total_count: 1 }
      if m[:business_type]
        doc[:business_count] = 1
      else
        doc[:dealer_count] = 1
      end
      ms.inc(doc)
      # 月
      ms = MerchantSummary.find_or_create_by!(merchant_id: m[:platform_merchant_id], w_date: m.created_at.strftime('%Y-%m'))
      doc = { total_count: 1 }
      if m[:business_type]
        doc[:business_count] = 1
      else
        doc[:dealer_count] = 1
      end
      ms.inc(doc)
    end
  end
end

def delete_summary w_date
  # 删除整月
  MerchantSummary.where(w_date: w_date.strftime('%Y-%m')).destroy_all
  # 删除每日
  w_date.all_month.each do |d|
    MerchantSummary.where(w_date: d.strftime('%F')).destroy_all
  end
end

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

date = ENV.fetch('w_date', nil) || nil
act = ENV.fetch('act', nil) || nil
if date.present?
  if date.length == 6
    w_date = (date + '01').to_date
  else
    w_date = date&.to_date
  end
else
  w_date = nil
end

if act.present?
  begin
    Debug.log(title: 'delete_merchant_summary_log_start', w_date: date.to_s)
    if w_date.present?
      delete_summary(w_date)
    end
    Debug.log(title: 'delete_merchant_summary_log_end', w_date: date.to_s)
  rescue Exception => e
    Debug.log_ex($!, title: 'delete_merchant_summary_log_error')
  end
else
  begin
    Debug.log(title: 'make_merchant_summary_log_start', w_date: date.to_s)
    if w_date.present?
      if date.to_s.length == 6
        # 需要处理一个月
        make_summary(w_date)
      else
        # 只处理一天
        # make_summary(w_date)
      end
    end
    Debug.log(title: 'make_merchant_summary_log_end', w_date: date.to_s)
  rescue Exception => e
    Debug.log_ex($!, title: 'make_merchant_summary_log_error')
  end
end

# JASON_ENV="development" ruby make_merchant_summary.rb
# 00 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby make_merchant_summary.rb'
# JASON_ENV="production" ruby make_merchant_summary.rb
# 00 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby make_merchant_summary.rb'
