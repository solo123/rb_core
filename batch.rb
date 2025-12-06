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

# require 'irb'
# ARGV.clear # otherwise all script parameters get passed to IRB
# IRB.start

# ::Mongoid::Tasks::Database.remove_indexes([Ns::MerchantConfig])
# ::Mongoid::Tasks::Database.create_indexes([Ns::MerchantConfig])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::PayOrder])
# ::Mongoid::Tasks::Database.create_indexes([Ns::PayOrder])

# ::Mongoid::Tasks::Database.remove_indexes([Ns::AuditLog])
# ::Mongoid::Tasks::Database.create_indexes([Ns::AuditLog])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::Order])
# ::Mongoid::Tasks::Database.create_indexes([Ns::Order])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::OrderType])
# ::Mongoid::Tasks::Database.create_indexes([Ns::OrderType])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::InterestTemplate])
# ::Mongoid::Tasks::Database.create_indexes([Ns::InterestTemplate])

# 20200708 通联上游对账单未生成
# w_date = '2020-07-06'.to_date
# UpstreamDailyBill::Tl.download(w_date)
# UpstreamDailyBill::Tl.wirte_pooul_bill(w_date)
# PooulDailyBillSummary.make_bills(w_date)

# 更改merchant_user_binding的expire_at
# MerchantUserBinding.all.each do |mub|
#   mub.update(expired_at: 100.years.since, expire_at: nil)
# end
# ::Mongoid::Tasks::Database.remove_indexes([Ns::MerchantUserBinding])
# ::Mongoid::Tasks::Database.create_indexes([Ns::MerchantUserBinding])
# notify_job添加唯一索引
# ::Mongoid::Tasks::Database.remove_indexes([Ns::NotifyJob])
# ::Mongoid::Tasks::Database.create_indexes([Ns::NotifyJob])

# date = ENV.fetch('date', nil)
# if date.present?
#   w_date = date.to_date
#   PooulDailyBillSummary.make_bills(w_date)
# end

# w_date = '2020-11-16'.to_date
# UpstreamDailyBill::Tl.wirte_pooul_bill(w_date)
# UpstreamDailyBill::Ccb.wirte_bill(w_date) # ccb的detail写入以我们自己的为准
# UpstreamDailyBill::Cmbc.wirte_bill(w_date) # 小微的detail写入以我们自己的为准
# UpstreamDailyBill::Zf.wirte_bill(w_date) # 中付的detail写入以我们自己的为准
# UpstreamDailyBill::Zt.wirte_bill(w_date) # 中投的detail写入以我们自己的为准
# UpstreamDailyBill::Hicard.wirte_bill(w_date) # 汇卡的detail写入以我们自己的为准
# PooulDailyBillSummary.make_bills(w_date)

# w_dates = ['20210414', '20210430', '20210515']
# w_dates.each do |d_date|

#   w_date = d_date.to_date
#   fname = '/js/websites/data/ztfzout_bills/%s.csv'
#   pr = PayRoute.where(zt_platmerid: 'CF2002020186').first
#   remote_file = "2021/cas_pay_CF2002020186_#{ w_date.strftime('%Y%m%d') }.txt"
#   local_file = fname % (pr[:zt_bill_user] + '-' + w_date.strftime('%Y%m%d'))
#   arr = []
#   # 使用ftp获取对账单
#   ftp = Net::FTP.new('115.182.208.135')
#   ftp.login(pr[:zt_bill_user], pr[:zt_bill_pwd])
#   ftp.get(remote_file, local_file)
#   ftp.close
#   File.open(local_file, "r") do |f|
#     i = 1
#     f.each_line do |line|
#       data = line.split('|')
#       # arr << data if data.length == 19 # 15列数据是汇总，19列数据是明细
#       arr << data if i > 1
#       i += 1
#     end
#   end

#   UpstreamDailyBill::Ztfzout.make_details(arr, w_date)
#   UpstreamDailyBill::Ztfzout.wirte_pooul_bill(w_date)

#   begin
#     PooulDailyBillSummary.make_bills(w_date)
#   rescue
#     Debug.log(title: 'ztfzout_make_bills_err', debug_doc: ex_debug_info($!))
#   end

# end

# ::Mongoid::Tasks::Database.remove_indexes([Ns::RequestLog])
# ::Mongoid::Tasks::Database.create_indexes([Ns::RequestLog])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::RequestSummary])
# ::Mongoid::Tasks::Database.create_indexes([Ns::RequestSummary])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::PooulDailyBillSummary])
# ::Mongoid::Tasks::Database.create_indexes([Ns::PooulDailyBillSummary])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::BillSummary])
# ::Mongoid::Tasks::Database.create_indexes([Ns::BillSummary])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::MerchantSummary])
# ::Mongoid::Tasks::Database.create_indexes([Ns::MerchantSummary])

# ::Mongoid::Tasks::Database.remove_indexes([Ns::DayBalanceIn])
# ::Mongoid::Tasks::Database.create_indexes([Ns::DayBalanceIn])

# puts IpLimit.last.destroy
# puts IpLimit.where(id: '600f9731d61dc82b9db3fb5d').destroy

# PayOrder.remove_indexes
# PayOrder.create_indexes

# 三头六臂需要重新生成16号对账单
# {
#   "_id"=>2742935,
#   "_type"=>"Ns::PooulDailyBillDetail::Zt",
#   "bank_type"=>"OTHERS",
#   "body"=>"直营店或者服务商通过收款单收款",
#   "created_at"=>2021-09-03 14:08:15 +0800,
#   "mch_trade_id"=>"71210903140743944129.1",
#   "merchant_id"=>"1686710185737119",
#   "openid"=>"oRXdVszrgK__W7nNK8qkrXNQVYaw",
#   "partner_mch_id"=>70534,
#   "pay_type"=>"wechat.jsapi",
#   "platform_merchant_id"=>"5731095191390082",
#   "pooul_daily_bill_summary_id"=>1384974,
#   "refund_fee"=>60000,
#   "refund_order_id"=>BSON::ObjectId('6142f1c9be1d2d661c26c06e'),
#   "settle_fee"=>168, "settle_method"=>1,
#   "settle_rate"=>28,
#   "short_name"=>"车雄",
#   "sub_mch_id"=>"CF2000732111",
#   "tally_date"=>"2021-09-03",
#   "total_fee"=>0,
#   "trade_at"=>2021-09-03 14:08:15 +0800,
#   "trade_fee"=>-168,
#   "trade_state"=>1,
#   "w_date"=>2021-09-16 00:00:00 UTC
# }
# d = PooulDailyBillDetail.find(2742935)
# puts d.as_json
# d.destroy
# w_date = '2021-09-16'.to_date
# PooulDailyBillSummary.make_bills(w_date)

# 获取token
# url = 'https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=wx79f3783ab5cd5d05&secret=48c4ccd52cadddefe254a365c3815e83'
# resp = Json HTTParty.get(url).body
# # 生成小程序URL Link
# url = 'https://api.weixin.qq.com/wxa/generate_urllink?access_token=' + resp[:access_token]
# doc = {
#   path: 'pages/index/index',
#   # query: scene,
#   is_expire: false,
#   env_version: 'trial',
# }
# resp = HTTParty.post(url, body: doc.to_json)
# puts resp

# -- 添加每月定时任务，生成上月汇总数据
# -- 检查verify_code_err_xxx有多少个
# es = ErrMsg.where(_id: /verify_code_err_/).all
# es.each do |e|
#   # puts e._id if !e._id.start_with?('verify_code_err_')
#   # 删除err_msg
#   # e.destroy
# end

# AppConfig.create(
#   subject: 21, # 苏宁
#   use_for: 2, # 小程序/公众号
#   appid: 'wx0aa3362326db7baf',
#   secret: '970e0a5aaa21caf17a18842d9f9a5842',
# )

# 按照下面的命令执行
# JASON_ENV="development" ruby batch.rb
# JASON_ENV="production" ruby batch.rb
