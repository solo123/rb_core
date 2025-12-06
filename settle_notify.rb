require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

require_rel %w[auto_load]

# def cmbc_query_trans(m, from, to) # 分销易明细查询
#   page_size = 20
#   page_no = 1
#   cmbc_trans = []
#   first_result = cmbc_query_trans_loop(m, from, to, page_size, page_no)
#   if first_result[:counts].to_i > 0
#     all_num = first_result[:counts].to_i
#     # puts all_num
#     if all_num > page_size * page_no
#       cmbc_trans = first_result[:list].to_a
#       # 如果总数比我们设定的循环数要多，就开始循环获取剩余的数据
#       (all_num / page_size + 1).times do |i|
#         next if i == 0
#         page_no += 1
#         new_result = cmbc_query_trans_loop(m, from, to, page_size, page_no)
#         info = new_result[:list].to_a
#         cmbc_trans += info
#       end
#     else
#       cmbc_trans = first_result[:list].to_a
#     end
#   end
#   # puts cmbc_trans.count
#   cmbc_trans
# end

# def cmbc_query_trans_loop(m, from, to, page_size, page_no) # 分销易明细查询 循环
#   now = Time.current
#   data = {
#     accountNumber: m.cmbc_config[:ecp_account_number],
#     dateFrom: from,
#     dateTo: to,
#     pageLines: page_size,
#     pageNum: page_no
#   }
#   data = data.merge({ signNo: m[:cmbc_config][:sign_no] }).compact

#   doc = {
#     transCode: 'SCS_Q000004', # 交易码
#     transType: '000010', # 交易业务类型，固定000010
#     version: '02',
#     reqSeq: nonce_str32, # 请求方流水号
#     reqTime: now.strftime('%Y%m%d%H%M%S%L'),
#     transDate: now.strftime('%Y%m%d'),
#     transTime: now.strftime('%H%M%S%L'),
#     charset: 'UTF-8',
#     merchantNum: m.cmbc_config[:ecp_merchant_num],
#     productCode: '10030011', # 需要去要下产品编码
#     systemCode: '734', # 系统编号
#     remark: '',
#     reserve: '',
#     reserve2: '',
#     sgntr: CmbcUtils.sign(data, m),
#     body: CmbcUtils.encrypt(data)
#   }
#   # puts doc
#   if m.cmbc_config[:ecp_pfx]
#     response = HTTParty.post(m.cmbc_config[:ecp_url], body: doc, p12: File.read(PFX_FILE % m.id), p12_password: m.cmbc_config[:pfx_pwd])
#   else
#     response = HTTParty.post(m.cmbc_config[:ecp_url], body: doc)
#   end
#   resp = JSON.parse(response.body)

#   if resp['respCode'] == '0000'
#     body = CmbcUtils.decrypt(resp['body'], m)
#     if CmbcUtils.verify(resp['sgntr'], body)
#       data = Json(body)
#       return data
#     else
#       Debug.log resp.merge(title: 'settle_notify_cmbc_query_trans_loop, verify fail')
#       Pony.mail(
#         :to      => 'support@pooul.cn',
#         :subject => '结算时分销易轮询验签失败',
#         :body    => "结算时分销易轮询验签失败, 环境: #{ MyEnv.config[:stage] }, 返回信息: #{ response }",
#       )
#       return {}
#     end
#   else
#     Debug.log resp.merge(title: 'settle_notify_cmbc_query_trans_loop, respCode not 0000')
#     Pony.mail(
#       :to      => 'support@pooul.cn',
#       :subject => '结算时分销易轮询查询失败',
#       :body    => "结算时分销易轮询查询失败，respCode不等于0000, 环境: #{ MyEnv.config[:stage] }, 返回信息: #{ response }",
#     )
#     return {}
#   end
# end

# MerchantConfig.where(send_settle_notify: true).each do |mc|
#   pm = PlatformMerchant.find(mc.merchant_id)
#   # 分销易流水查询
#   from = Time.current.strftime('%Y%m%d')
#   to = Time.current.strftime('%Y%m%d')
#   cmbc_trans = cmbc_query_trans(pm, from, to)
#   mc[:settle_info].each do |info|
#     pos = PayOrder.Constget(info[:channel_name].downcase).where(:created_at.gte => Time.current.yesterday.beginning_of_day.to_i, :created_at.lt => Time.current.yesterday.end_of_day.to_i, :merchant_id.in => pm.descendant_ids, settle_state: 2)
#     ros = RefundOrder.Constget(info[:channel_name].downcase).includes(:pay_order).where(:created_at.gte => Time.current.yesterday.beginning_of_day.to_i, :created_at.lt => Time.current.yesterday.end_of_day.to_i, :merchant_id.in => pm.descendant_ids, settle_state: 2)
#     po_fee_sum = pos.inject(0){ |sum, po| sum + po[:settle_fee] }
#     ro_fee_sum = 0
#     ros.each do |ro|
#       ro_fee_sum += (ro.refund_fee - calc_trade_fee(ro.refund_fee, ro.pay_order.settle_rate))
#     end
#     tran = cmbc_trans.select{ |tran| tran[:rcvAcctNumber] == info[:settle_num] && tran[:rcvAcctName] == info[:settle_name] }.first
#     if tran.blank?
#       Debug.log title: 'settle_notify_tran_err', body: { merchant_id: mc.merchant_id, po_fee_sum: po_fee_sum, ro_fee_sum: ro_fee_sum, settle_info: info }
#       Pony.mail(
#         :to      => 'support@pooul.cn',
#         :subject => '结算时无对应结算流水',
#         :body    => "结算时无对应结算流水，环境: #{ MyEnv.config[:stage] }, 平台商户号: #{ mc.merchant_id }, 订单结算总金额: #{ po_fee_sum }, 退款结算总金额: #{ ro_fee_sum }, 结算信息: #{ info.to_json }",
#       )
#       next
#     end
#     if tran[:amount].to_s.to_cent == po_fee_sum - ro_fee_sum
#       pos.update_all(settle_state: 3)
#       ros.update_all(settle_state: 3)
#     else
#       Debug.log title: 'settle_notify_with_fee_err', body: { merchant_id: mc.merchant_id, po_fee_sum: po_fee_sum, ro_fee_sum: ro_fee_sum, amount: tran[:amount].to_cent }
#       Pony.mail(
#         :to      => 'support@pooul.cn',
#         :subject => '结算时与上游打款对应不上',
#         :body    => "结算时与上游打款对应不上，环境: #{ MyEnv.config[:stage] }, 平台商户号: #{ mc.merchant_id }, 订单结算总金额: #{ po_fee_sum }, 退款结算总金额: #{ ro_fee_sum }, 银行流水: #{ tran[:amount].to_cent }",
#       )
#     end
#   end
# end

date = Date.parse(ENV.fetch('Date', Date.current.to_s))
MerchantConfig.where(send_settle_notify: true).each do |mc|
  pm = PlatformMerchant.find(mc.merchant_id)
  # 分销易流水查询
  cmbc_trans = EcpRedund.where(platform_merchant_id: pm.id, transDate: date)
  mc[:settle_info].each do |info|
    # 中投这边工作日才结算
    if info[:channel_name].downcase == 'zt'
      w_date = date
      q = {
        year: w_date.year,
        month: w_date.month,
        day: w_date.day
      }
      ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
      next unless ztfz_settle
      w_date = w_date.yesterday
      # 循环往前找到上一个结算日
      pull_sign = true
      while pull_sign do
        q = {
          year: w_date.year,
          month: w_date.month,
          day: w_date.day
        }
        ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
        if ztfz_settle
          pull_sign = false
        else
          w_date = w_date.yesterday
        end
      end
    else
      w_date = date.yesterday
    end
    pos = PayOrder.Constget(info[:channel_name].downcase).where(:created_at.gte => w_date.beginning_of_day.to_i, :created_at.lt => date.beginning_of_day.to_i, :merchant_id.in => pm.descendant_ids, settle_state: 2)
    ros = RefundOrder.Constget(info[:channel_name].downcase).includes(:pay_order).where(:created_at.gte => w_date.beginning_of_day.to_i, :created_at.lt => date.beginning_of_day.to_i, :merchant_id.in => pm.descendant_ids, settle_state: 2)
    po_fee_sum = pos.inject(0){ |sum, po| sum + po[:settle_fee] }
    ro_fee_sum = 0
    ros.each do |ro|
      ro_fee_sum += (ro.refund_fee - calc_trade_fee(ro.refund_fee, ro.pay_order.settle_rate))
    end
    tran = cmbc_trans.select{ |tran| tran[:rcvAcctNumber] == info[:settle_num] && tran[:rcvAcctName] == info[:settle_name] }.first
    if tran.blank?
      Debug.log title: 'settle_notify_tran_err', body: { merchant_id: mc.merchant_id, po_fee_sum: po_fee_sum, ro_fee_sum: ro_fee_sum, settle_info: info }
      Pony.mail(
        :to      => 'support@pooul.cn',
        :subject => '结算时无对应结算流水',
        :body    => "结算时无对应结算流水，环境: #{ MyEnv.config[:stage] }, 平台商户号: #{ mc.merchant_id }, 订单结算总金额: #{ po_fee_sum }, 退款结算总金额: #{ ro_fee_sum }, 结算信息: #{ info.to_json }",
      )
      next
    end
    if tran[:amount].to_s.to_cent == po_fee_sum - ro_fee_sum
      pos.update_all(settle_state: 3)
      ros.update_all(settle_state: 3)
    else
      Debug.log title: 'settle_notify_with_fee_err', body: { merchant_id: mc.merchant_id, po_fee_sum: po_fee_sum, ro_fee_sum: ro_fee_sum, settle_info: info, amount: tran[:amount].to_s.to_cent }
      Pony.mail(
        :to      => 'support@pooul.cn',
        :subject => '结算时与上游打款对应不上',
        :body    => "结算时与上游打款对应不上，环境: #{ MyEnv.config[:stage] }, 平台商户号: #{ mc.merchant_id }, 订单结算总金额: #{ po_fee_sum }, 退款结算总金额: #{ ro_fee_sum }, 结算信息: #{ info.to_json }, 银行流水: #{ tran[:amount].to_s.to_cent }",
      )
    end
  end
end

# JASON_ENV="development" ruby settle_notify.rb
# 00 15 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby settle_notify.rb'
# JASON_ENV="production" ruby settle_notify.rb
# 00 15 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby settle_notify.rb'
