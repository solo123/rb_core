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

# ::Mongoid::Tasks::Database.remove_indexes([Ns::SmsJob])
# ::Mongoid::Tasks::Database.create_indexes([Ns::SmsJob])

# SysConfig.create(pooul_pay: { sms_merchant_id: '9526766181235860' })

# require 'eventmachine'
# # require 'evma_httpserver'
# require 'em-http'
# require 'json'

# auth = 'bda1bb1a9add66c0c78fa1b2255a313f97043d6d'
# url = 'https://api-dev.pooul.com/cmbc_ecp/fund_details?merchant_id=6795143518689787&date_start=20200201&date_end=20200206&page_size=15&page_no=1'
# res = []
# EM.run do
#   100.times do |i|
#     http = EM::HttpRequest.new(url).send(:get, { head: { authorization: auth } })

#     http.callback do |s|
#       r = JSON.parse(http.response)
#       # puts r unless r['code'] == 262
#       puts r['code'].to_s + ': ' + i.to_s
#       # p http.class, s.class, '---',  http.response_header.class, http.response.class
#       res << 1
#       EM.stop if res.length == 100
#     end

#     http.errback do |s|
#       # p http.class, '!!!', s.class, '---', http.error.class, http.error
#       puts http.error.to_s + ': ' + i.to_s
#       # EM.stop
#     end
#   end
#   # EM.stop
# end

# # 1.times do |i|
# #   response = HTTParty.get(url, headers: { authorization: auth }).parsed_response
# #   unless response['code'] == 262
# #     puts response
# #   end
# # end
# puts Time.now

# tos = TradeOrder.where(count: { '$gt' => 1 }).group(_id: '$biz_id', count: { '$sum' => 1 }).pipeline
# tos = TradeOrder.collection.aggregate([
#   { '$group' => { _id: '$biz_id', count: { '$sum' => 1 } } },
#   { '$match' => { count: { '$gt' => 1 } } }
# ])

# 获取所有的_type有多少种
# Ns::TradeOrder::Expend::InternalTransfer
# Ns::TradeOrder::Income::InternalTransfer
# Ns::TradeOrder::Income::CmbcFund
# Ns::TradeOrder::Expend::AuthDeduct
# Ns::TradeOrder::Income::AuthDeduct
# Ns::TradeOrder::Income::Alipay
# Ns::TradeOrder::Income::Wechat
# Ns::TradeOrder::Income::BankCard
# puts TradeOrder.in(biz_id: tos.map{ |to| to['_id'] }).pluck(:_type).uniq

# 删除所有的授权收款
# TradeOrder.in(biz_id: tos.map{ |to| to['_id'] }).in(_type: ['Ns::TradeOrder::Income::AuthDeduct', 'Ns::TradeOrder::Expend::AuthDeduct']).each do |to|
#   to.destroy
# end

# 删除重复的pay_order交易
# repeats = []
# TradeOrder.in(biz_id: tos.map{ |to| to['_id'] }).in(_type: ['Ns::TradeOrder::Income::Alipay', 'Ns::TradeOrder::Income::Wechat', 'Ns::TradeOrder::Income::BankCard']).each do |to|
#   repeats << to
# end
# repeats.uniq!{ |to| to.biz_id }.each do |to|
#   to.destroy
# end

# 测试环境删除重复的cmbc_fund记录
# repeats = []
# TradeOrder.in(biz_id: tos.map{ |to| to['_id'] }).in(_type: ['Ns::TradeOrder::Income::CmbcFund']).each do |to|
#   repeats << to
# end
# repeats.uniq!{ |to| to.biz_id }.each do |to|
#   to.destroy
# end

# arr = [0, 0, 0, 0]
# types = []

# # puts tos.to_a
# tos.to_a.each do |to|
#   check_time
#   o = TradeOrder.where(biz_id: to['_id']).all
#   if o.first._type['InternalTransfer']
#     arr[0] += 1
#   elsif o.first._type['CmbcFund']
#     arr[1] += 1
#   elsif o.first._type['Income::Wechat'] || o.first._type['Income::Alipay'] || o.first._type['Income::Quickpay'] || o.first._type['Income::BankCard'] || o.first._type['Income::Ecp']
#     puts 'pay_order: '
#     puts to['_id']
#     arr[2] += 1
#   else
#     puts 'other: '
#     puts to['_id']
#     arr[3] += 1
#   end
#   types << o.first._type unless types.include?(o.first._type)
# end
# puts 'tran_l: ' + arr[0].to_s
# puts 'cmbc_fund_l: ' + arr[1].to_s
# puts 'pay_order_l: ' + arr[2].to_s
# puts 'other: ' + arr[3].to_s
# puts types

# 测试环境trade_order中pay_order重复的交易
# 5cc865c901c911554da19efb
# 5cd042da01c9117a5d187a2f
# 5cc2727801c911477ea00080

# 贷易还测试
# AppConfig.create(subject: 15, use_for: 1, appid: 'wxdfe9ade9380c372b', secret: '27cfc2f6378dc79ed6cc6217487bfcd7') # 已配
# AppConfig.create(subject: 15, use_for: 2, appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d') # 已配
# AppConfig.create(subject: 15, use_for: 3, appid: 'wx72edf9d58b660ae9', secret: 'a94aa6538787e0df4a5b09de46693a0d') # 已配
# AppConfig.create(subject: 15, use_for: 11, sign_name: '贷易还', template_id: 'SMS_135043894')
# AppConfig.create(subject: 15, use_for: 12, sign_name: '贷易还', template_id: 'SMS_170181010')
# AppConfig.create(subject: 15, use_for: 13, sign_name: '贷易还', template_id: 'SMS_163052400')

# 贷易还生产
# AppConfig.create(subject: 15, use_for: 1, appid: 'wxab0e2461ba50ac39', secret: '8a62af340e91e708eecc58db31324ad6') # 已配
# AppConfig.create(subject: 15, use_for: 2, appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d') # 已配
# AppConfig.create(subject: 15, use_for: 3, appid: 'wx72edf9d58b660ae9', secret: 'a94aa6538787e0df4a5b09de46693a0d') # 已配
# AppConfig.create(subject: 15, use_for: 11, sign_name: '贷易还', template_id: 'SMS_135043894')
# AppConfig.create(subject: 15, use_for: 12, sign_name: '贷易还', template_id: 'SMS_170181010')
# AppConfig.create(subject: 15, use_for: 13, sign_name: '贷易还', template_id: 'SMS_163052400')

# LoanApply::Jsjf.destroy_all
# ::Mongoid::Tasks::Database.create_indexes([Ns::LoanApply])
# ::Mongoid::Tasks::Database.create_indexes([Ns::LoanRecord])

# w_date = '2019-08-18'.to_date
# po = PayOrder.find('5d58b77201c91143dfa2af2d')
# bill_info = {
#   trade_at: po.created_at,
#   tally_date: po.created_at.strftime('%F'),
#   out_trade_id: nil,
#   trade_state: 0,
#   pay_order_id: po.id,
#   total_fee: po.total_fee,
#   channel_name: nil,
#   w_date: w_date
# }
# m = po.merchant
# order_info = po.slice(UpstreamDailyBill::PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
# pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
# pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zt)
# PooulDailyBillSummary.make_bills(w_date)

# ::Mongoid::Tasks::Database.create_indexes([Ns::EcpRedund])

# v会员，生产要加上
# AppConfig.create(subject: 14, use_for: 1, appid: 'wxf3e706dd31d07dd6', secret: '002e6d7a9de8dad9a3aebd7204de57ff')

# mids = Merchant.find('8140027438050847').descendant_ids
# puts CreditOrder.in(merchant_id: mids).ne(status: 3).count
# puts CreditOrder.in(merchant_id: mids).where(status: 3).count
# CreditOrder.in(merchant_id: mids).update_all(status: 3)

# AppConfig.destroy_all
# AutoIncId.find('AppConfig').update(next: 0)
# # 美宝易测试生产通用
# AppConfig.create(subject: 11, use_for: 1, appid: 'wxce6da2ce2abf24f6', secret: '9a378b6b4f76b7781eb44a9b68de7c80')
# AppConfig.create(subject: 11, use_for: 2, appid: 'wx7f5cec691451fc7d', secret: 'b89480f83341e988ca8abcc1a9be93cc')
# AppConfig.create(subject: 11, use_for: 3, appid: 'wx8f62bca1524d37cd', secret: '284a70752c5599611be17f72892065f6')
# AppConfig.create(subject: 11, use_for: 11, sign_name: '美宝易', template_id: 'SMS_135043894')
# AppConfig.create(subject: 11, use_for: 12, sign_name: '美宝易', template_id: 'SMS_170181010')
# AppConfig.create(subject: 11, use_for: 13, sign_name: '美宝易', template_id: 'SMS_163052400')
# # 租赁测试生产通用
# AppConfig.create(subject: 12, use_for: 1, appid: 'wxebfd4f5420a69ad6', secret: 'fe37cbf2c4a5839e3ad4db77bb31c59c')
# AppConfig.create(subject: 12, use_for: 2, appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d')
# AppConfig.create(subject: 12, use_for: 3, appid: 'wx070c39577bb7fd93', secret: '10b647102b5f6f809c98e953648724d8')
# AppConfig.create(subject: 12, use_for: 11, sign_name: '租赁e缴款', template_id: 'SMS_135043894')
# AppConfig.create(subject: 12, use_for: 12, sign_name: '租赁e缴款', template_id: 'SMS_170180350')
# AppConfig.create(subject: 12, use_for: 13, sign_name: '租赁e缴款', template_id: 'SMS_170155518')
# # 分销易测试
# AppConfig.create(subject: 13, use_for: 1, appid: 'wx79f3783ab5cd5d05', secret: '604c0545c7430baf11d6398d35ea94c1')
# AppConfig.create(subject: 13, use_for: 2, appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d')
# AppConfig.create(subject: 13, use_for: 3, appid: 'wx039854f9ff682344', secret: 'f46f0fc1ca93c73a78deeb06072472cb')
# AppConfig.create(subject: 13, use_for: 11, sign_name: '分销易', template_id: 'SMS_135043894')
# AppConfig.create(subject: 13, use_for: 12, sign_name: '分销易', template_id: 'SMS_166376055')
# AppConfig.create(subject: 13, use_for: 13, sign_name: '分销易', template_id: 'SMS_163052400')
# # 分销易生产
# AppConfig.create(subject: 13, use_for: 1, appid: 'wxaddb65bc55bd41de', secret: '97eea42adce3203c9ea29ee9a811d619')
# AppConfig.create(subject: 13, use_for: 2, appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d')
# AppConfig.create(subject: 13, use_for: 3, appid: 'wx48949174843207fd', secret: '740ba2c7c874d0ecb456a1d0b93e68c3')
# AppConfig.create(subject: 13, use_for: 11, sign_name: '分销易', template_id: 'SMS_135043894')
# AppConfig.create(subject: 13, use_for: 12, sign_name: '分销易', template_id: 'SMS_167041005')
# AppConfig.create(subject: 13, use_for: 13, sign_name: '分销易', template_id: 'SMS_163052400')

# w_date = '20190630'.to_date
# UpstreamDailyBill::Wechat.wirte_pooul_bill(w_date)
# UpstreamDailyBill::Alipay.wirte_pooul_bill(w_date)
# UpstreamDailyBill::Tl.wirte_pooul_bill(w_date)
# # Ccb.wirte_pooul_bill(w_date)
# UpstreamDailyBill::Ccb.wirte_bill(w_date) # ccb的detail写入以我们自己的为准
# UpstreamDailyBill::Cmbc.wirte_bill(w_date) # 小微的detail写入以我们自己的为准
# UpstreamDailyBill::Zf.wirte_bill(w_date) # 中付的detail写入以我们自己的为准
# UpstreamDailyBill::Zt.wirte_bill(w_date) # 中投的detail写入以我们自己的为准
# PooulDailyBillSummary.make_bills(w_date)

# ::Mongoid::Tasks::Database.create_indexes([Ns::Category])
# ::Mongoid::Tasks::Database.create_indexes([Ns::PlasticOrder])

# ::Mongoid::Tasks::Database.create_indexes([Ns::RoyaltyParam])

# mobiles = ['13500000001', '13500000002', '13500000003', '13500000004', '13500000005']
# mobiles.each do |mobile|
#   u = User.find_by(mobile: mobile)
#   u.password = '123'
#   u.save
# end

# ::Mongoid::Tasks::Database.remove_indexes([Ns::TmpToken])
# ::Mongoid::Tasks::Database.create_indexes([Ns::TmpToken])
# ::Mongoid::Tasks::Database.remove_indexes([Ns::TradeOrder])
# ::Mongoid::Tasks::Database.create_indexes([Ns::TradeOrder])
# AutoIncId.find('Ns::Role').update(next: 0)
# Role::Basic.destroy_all
# 核心企业-分销易
# privs = [111, 112, 113, 114, 115, 116, 121, 122, 131, 132, 141, 142, 143, 144, 145, 146, 151, 152, 153, 154, 161, 162, 163, 164, 171, 172, 173, 174, 191]
# Role::Basic.create(name: '核心企业-分销易', part: 1, use_for: 1, sort: 1, have_privs: privs)
# # 业务员
# privs = [111, 112, 113, 114, 115, 116, 121, 122, 131, 132, 141, 143, 144, 145, 151, 152, 153, 154, 161, 162, 163, 164]
# Role::Basic.create(name: '业务员', part: 2, use_for: 2, sort: 11, have_privs: privs)
# # 供应商
# privs = [121, 131, 141, 144, 147]
# Role::Basic.create(name: '供应商', part: 3, use_for: 2, sort: 12, have_privs: privs)
# # 代理商
# privs = [111, 112, 113, 114, 115, 121, 122, 131, 132, 141, 143, 144, 145, 151, 152, 153, 154, 161, 162, 163, 164, 181]
# Role::Basic.create(name: '代理商', part: 4, use_for: 2, sort: 13, have_privs: privs)
# # 经销商
# privs = [121, 131, 141, 143, 144, 151, 152, 153, 154, 181]
# Role::Basic.create(name: '经销商', part: 5, use_for: 2, sort: 14, have_privs: privs)
# # 普尔翰达
# privs = [111, 112, 113, 114, 115, 116, 121, 122, 131, 132, 141, 142, 143, 144, 145, 146, 147, 148, 151, 152, 153, 154, 161, 162, 163, 164, 171, 172, 173, 174, 181, 191, 511, 512, 513, 521, 522]
# Role::Basic.create(name: '普尔瀚达', part: 6, use_for: 3, sort: 1, have_privs: privs)
# # 合作伙伴
# privs = [111, 112, 113, 114, 122, 132, 141, 144, 145, 151, 152, 153, 154]
# Role::Basic.create(name: '合作伙伴', part: 7, use_for: 4, sort: 1, have_privs: privs)
# # 普通商户
# privs = [121, 131, 151, 152, 153, 154, 181, 191]
# Role::Basic.create(name: '普通商户', part: 8, use_for: 5, sort: 1, have_privs: privs)
# # 集团商户
# privs = [111, 121, 122, 131, 132, 141, 144, 145, 148, 151, 152, 153, 154]
# Role::Basic.create(name: '集团商户', part: 9, use_for: 6, sort: 1, have_privs: privs)
# # 核心企业-分账易
# privs = [111, 112, 113, 114, 115, 121, 122, 131, 132, 141, 142, 143, 144, 145, 146, 147, 151, 152, 153, 154, 161, 162, 163, 164, 171, 172, 173, 191]
# Role::Basic.create(name: '核心企业-分账易', part: 1, use_for: 1, sort: 2, have_privs: privs)

# # 更新现有商户的角色
# # 更新现有商户所绑定用户为超级管理员
# Merchant.all.each do |m|
#   case m._type
#   when 'Ns::PooulMerchant'
#     m.update(role_id: 6)
#   when 'Ns::PartnerMerchant'
#     m.update(role_id: 7)
#   when 'Ns::CommMerchant'
#     m.update(role_id: 8)
#   when 'Ns::PlatformMerchant'
#     m.update(role_id: 1)
#   when 'Ns::TenantMerchant'
#     m.update(role_id: 5)
#   when 'Ns::GroupMerchant'
#     m.update(role_id: 9)
#   else
#   end
#   MerchantUserBinding.where(merchant_id: m.id).each do |mub|
#     mub.update(is_admin: true)
#   end
#   check_time('Merchant')
# end

# def create_indexes
#   ::Mongoid::Tasks::Database.create_indexes
# end

# def remove_undefined_indexes
#   ::Mongoid::Tasks::Database.remove_undefined_indexes
# end

# def remove_indexes
#   ::Mongoid::Tasks::Database.remove_indexes
# end

# def refresh_indexes
#   remove_indexes
#   create_indexes
# end

# refresh_indexes

# CmbcFund.asc(:created_at).all.each do |cf|
#   to = TradeOrder.where(biz_id: cf.id).first
#   if to.nil? && cf.platform_merchant_id != '4855116041108808'
#     TradeOrder.cmbc_fund_add(cf)
#   end
#   check_time
# end

# 导出商户绑定的一些数据作为分析
# CSV.open("/mer_test.csv", "wb") do |csv|
#   Merchant.all.each do |m|
#     next if m.pooul_merchant?
#     MerchantUserBinding.where(merchant_id: m.id).desc(:created_at).each_with_index do |mub, i|
#       csv << [m.id, m._type, m.parent.try(:business).try(:[], :short_name), m.try(:business).try(:[], :short_name), mub.user&.login_name&.join(';'), (i + 1), mub.created_at.strftime('%Y-%m-%d %H:%M:%S')]
#       check_time('CSV')
#     end
#   end
# end

# 修补pay_order错误数据
# TradeOrder.where(created_at: { '$gte' => Time.parse('2019-04-25 20:23:11').to_i, '$lte' => '2019-04-25 21:22:40' }).each do |to|
#   if to.try(:pay_type)
#     m = to.merchant
#     mr = MerchantFeeRate.find_by(merchant_id: m.id, pay_type: to.try(:pay_type)) rescue nil
#     if TenantMerchant === m
#       mr_p = MerchantFeeRate.find_by(merchant_id: m[:platform_merchant_id], pay_type: to.try(:pay_type))
#       settle_rate = mr.dig(:tenant_settle_rate) || mr_p[:tenant_settle_rate]
#     else
#       settle_rate = mr[:settle_rate]
#     end
#     trade_fee = calc_trade_fee(to.total_fee, settle_rate)
#     settle_fee = to.total_fee - trade_fee
#     to.update(
#       settle_rate: settle_rate,
#       trade_fee: trade_fee,
#       settle_fee: settle_fee
#     )
#     PayOrder.find(to.biz_id).update(
#       settle_rate: settle_rate,
#       trade_fee: trade_fee,
#       settle_fee: settle_fee
#     )
#   end
# end
# PayOrder.where(created_at: { '$gte' => Time.parse('2019-04-25 20:23:11').to_i, '$lte' => '2019-04-25 21:22:40' }).each do |po|
#   # m = po.merchant
#   # mr = MerchantFeeRate.find_by(merchant_id: m.id, pay_type: po.try(:pay_type)) rescue nil
#   # if TenantMerchant === m
#   #   mr_p = MerchantFeeRate.find_by(merchant_id: m[:platform_merchant_id], pay_type: po.try(:pay_type))
#   #   settle_rate = mr.dig(:tenant_settle_rate) || mr_p[:tenant_settle_rate]
#   # else
#   #   settle_rate = mr[:settle_rate]
#   # end
#   # trade_fee = calc_trade_fee(po.total_fee, settle_rate)
#   # settle_fee = po.total_fee - trade_fee
#   # po.update(
#   #   settle_rate: settle_rate,
#   #   trade_fee: trade_fee,
#   #   settle_fee: settle_fee
#   # )
#   if po.trade_state == 1
#     # po.order_notified('pay_order')
#     TradeOrder.pay_order_add(po) rescue nil
#   end
# end
# TradeOrder.in(_type: ['Ns::TradeOrder::Income::Wechat', 'Ns::TradeOrder::Income::Alipay']).where(created_at: { '$gte' => Time.parse('2019-04-25 20:23:11').to_i, '$lte' => '2019-04-25 21:22:40' }).each do |o|

# end

# 费率表遗弃，将费率信息存到路由中

# PayRoute.all.each do |pr|
#   rate = MerchantFeeRate.where(merchant_id: pr.merchant_id, pay_type: pr.pay_type.first).first
#   if rate
#     pr.update(rate.slice(:fee_rate, :settle_rate, :tenant_settle_rate))
#     check_time
#   end
# end

# 去掉platform_和tenant_前缀，这里不完全去掉，做一个冗余
# 更新生产时要注意新产生的数据不能更新
# PayOrder.all.each do |po|
#   if po.try(:tenant_settle_rate)
#     po.update(
#       settle_rate: po.try(:tenant_settle_rate),
#       trade_fee: po.try(:tenant_trade_fee),
#       settle_fee: po.try(:tenant_settle_fee)
#     )
#   end
#   check_time('PayOrder')
# end

# TradeOrder::Income::Wechat.all.each do |to|
#   if to.try(:tenant_settle_rate)
#     to.update(
#       settle_rate: to.try(:tenant_settle_rate),
#       trade_fee: to.try(:tenant_trade_fee),
#       settle_fee: to.try(:tenant_settle_fee)
#     )
#   end
#   check_time('TradeOrder::Wechat')
# end

# TradeOrder::Income::Alipay.all.each do |to|
#   if to.try(:tenant_settle_rate)
#     to.update(
#       settle_rate: to.try(:tenant_settle_rate),
#       trade_fee: to.try(:tenant_trade_fee),
#       settle_fee: to.try(:tenant_settle_fee)
#     )
#   end
#   check_time('TradeOrder::Alipay')
# end
# # detail以及summary 23，24号数据都有更新，current_summary没有更新
# PooulDailyBillDetail.where(w_date: { '$lt' => Date.current.yesterday.yesterday }).all.each do |to|
#   if to.try(:tenant_settle_rate)
#     to.update(
#       settle_rate: to.try(:tenant_settle_rate),
#       trade_fee: to.try(:tenant_trade_fee),
#       settle_fee: to.try(:tenant_settle_fee)
#     )
#   end
#   check_time('PooulDailyBillDetail')
# end
# # detail以及summary 23，24号数据都有更新，current_summary没有更新
# CurrentSummary.all.each do |cs|
#   cs.summary.each do |k, v|
#     v.each do |k2, v2|
#       if k2.to_s['tenant_']
#         k3 = k2.to_s.sub('tenant_', '')
#         cs.update(
#           "summary.#{k}.#{k3}" => cs.summary.try(:[], k).try(:[], k3).to_i + v2
#         )
#       end
#     end
#   end
#   check_time('CurrentSummary')
# end
# # detail以及summary 23，24号数据都有更新，current_summary没有更新
# PooulDailyBillSummary.all.each do |cs|
#   cs.summary.each do |k, v|
#     v.each do |k2, v2|
#       if k2.to_s['tenant_']
#         k3 = k2.to_s.sub('tenant_', '')
#         cs.update(
#           "summary.#{k}.#{k3}" => v2
#         )
#       end
#     end
#   end
#   check_time('PooulDailyBillSummary')
# end

### 修正生产detail以及记账
# date = Date.current.yesterday
# PooulDailyBillDetail.in(trade_state: [0]).where(w_date: date).each do |s|
#   s.update({
#     settle_rate: s.pay_order.tenant_settle_rate,
#     settle_fee: s.pay_order.tenant_settle_fee,
#     trade_fee: s.pay_order.tenant_trade_fee
#   })
#   BalanceAccount.log(
#     biz_id:       s[:pay_order_id],
#     biz_type:     2,
#     amount:       -s.pay_order.tenant_trade_fee,
#     trade_at:     s.trade_at,
#     merchant_id:  s[:merchant_id],
#     account_type: 1
#   )
# end
# PooulDailyBillSummary.make_bills(date)

### test

# po = PayOrder.create!({
#   merchant_id: '1333259781809471',
#   pay_type: 'wechat.jsapi',
#   mch_trade_id: 'test_preorder.1',
#   total_fee: 1,
#   body: 'test'
# })
# # po = PayOrder.find('5c8b43fe01c911149e84396c')
# puts po.id
# po.update(_type: 'Ns::PayOrder::Wechat')
# puts po

### test

# Merchant.all.each do |m|
#   if m.level_code_histories.count == 0
#     LevelCodeHistory.create({
#       merchant_id: m.id,
#       level_code: m.level_code,
#       start_at: m.created_at
#     })
#   end
#   check_time('Merchant')
# end

# TradeOrder.all.each do |to|
#   to.update(level_code: to.merchant.try(:level_code), updated_at: to.updated_at)
#   check_time('TradeOrder')
# end

# CurrentSummary.all.each do |cs|
#   cs.update(level_code: cs.merchant.try(:level_code))
#   check_time('CurrentSummary')
# end

# PooulDailyBillSummary.all.each do |ps|
#   ps.update(level_code: ps.merchant.try(:level_code))
#   check_time('PooulDailyBillSummary')
# end

# CmbcFund.all.each do |cf|
#   cf.update(level_code: cf.merchant.try(:level_code))
#   check_time('CmbcFund')
# end

# PayOrder.all.each do |po|
#   po.update(level_code: po.merchant.try(:level_code), updated_at: po.updated_at)
#   check_time('PayOrder')
# end

# RefundOrder.all.each do |ro|
#   ro.update(level_code: ro.merchant.try(:level_code), updated_at: ro.updated_at)
#   check_time('RefundOrder')
# end

# InternalTransfer.all.each do |it|
#   it.update(payer_level_code: it.payer_merchant.try(:level_code), payee_level_code: it.payee_merchant.try(:level_code))
#   check_time('InternalTransfer')
# end

# Withdraw.all.each do |w|
#   w.update(level_code: w.merchant.try(:level_code), updated_at: w.updated_at)
#   check_time('Withdraw')
# end

# AuthDeduct.all.each do |ad|
#   ad.update(level_code: ad.merchant.try(:level_code), target_level_code: ad.target_merchant.try(:level_code), updated_at: ad.updated_at)
#   check_time('AuthDeduct')
# end

# CommMerchant.all.each do |m|
#   m.merchant_config.update(show_refund: true)
#   check_time('Comm')
# end

# PlatformMerchant.all.each do |m|
#   m.merchant_config.update(show_refund: true)
#   check_time('Platform')
# end

# 修补trade_order
# ids = ['5cd3f7ce01c91167f39e699f', '5cd3fa2c01c9116e789e69a1', '5cd3face01c91172249e699f', '5cd3fb2d01c91173039e69af']
# ids.each do |id|
#   s = CmbcFund.find(id)
#   TradeOrder.cmbc_fund_add(s)
# end

# 按照下面的命令执行
# JASON_ENV="development" ruby change_parent.rb
# JASON_ENV="production" ruby change_parent.rb
