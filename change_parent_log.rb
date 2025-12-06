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

id = ENV.fetch('id', nil) || nil
if id.present?
  cp_log = ChangeParentLog.find(id)
  ci = 0
  i = 0
  begin
    err = []
    cp_log.body.each do |d|
      ci += 1
      m = Merchant.find(d[:mid])
      unless m.tenant_merchant?
        err << "第#{ci}行商户不是入驻商户"
        next
      end
      if d[:old_parent_id] != m[:parent_id]
        err << "第#{ci}行旧父级id填写错误"
        next
      end
      if d[:parent_id].in?(m.descendant_ids << m.id) || d[:old_parent_id] == d[:parent_id]
        err << "第#{ci}行新父级id填写错误"
        next
      end
    end
    if err.empty?
      cp_log.body.each do |d|
        i += 1
        m = Merchant.find(d[:mid])
        m.change_parent(d[:parent_id])
      end
      cp_log.update(status: 2)
    else
      cp_log.update(status: 3, err: err)
    end
  rescue
    cp_log.update(status: 3, fail_idx: i, debug: ex_debug_info($!))
  end
end

# 按照下面的命令执行
# JASON_ENV="development" ruby change_parent_log.rb
# JASON_ENV="production" ruby change_parent_log.rb
