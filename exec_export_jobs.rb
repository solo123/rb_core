require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

begin
  ExportJob.fetch_and_start
rescue Exception => e
  Debug.log_ex($!, title: 'exec_export_jobs_error')
  raise
end

# JASON_ENV="development" ruby exec_export_jobs.rb
# * * * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby exec_export_jobs.rb'
# JASON_ENV="production" ruby exec_export_jobs.rb
# * * * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby exec_export_jobs.rb'
