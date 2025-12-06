require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

require_rel %w[auto_load]

if env == 'development'
  merchant_id = '6795143518689787' # 测试 帝欧平台商户id
else
  merchant_id = '6745533341896431' # 生产 帝欧平台商户id
end
MCH = Merchant.find(merchant_id)

def cmbc_query_trans(from, to) # 分销易明细查询
  page_size = 20
  page_no = 1
  cmbc_trans = []
  first_result = cmbc_query_trans_loop(from, to, page_size, page_no)
  if first_result[:counts].to_i > 0
    all_num = first_result[:counts].to_i
    # puts all_num
    if all_num > page_size * page_no
      cmbc_trans = first_result[:list].to_a
      # 如果总数比我们设定的循环数要多，就开始循环获取剩余的数据
      (all_num / page_size + 1).times do |i|
        next if i == 0
        page_no += 1
        new_result = cmbc_query_trans_loop(from, to, page_size, page_no)
        info = new_result[:list].to_a
        cmbc_trans += info
      end
    else
      cmbc_trans = first_result[:list].to_a
    end
  end
  # puts cmbc_trans.count
  cmbc_trans
end

def cmbc_query_trans_loop(from, to, page_size, page_no) # 分销易明细查询 循环
  m = MCH
  now = Time.current
  data = {
    accountNumber: m.cmbc_config[:ecp_account_number],
    dateFrom: from,
    dateTo: to,
    pageLines: page_size,
    pageNum: page_no
  }
  data = data.merge({ signNo: m[:cmbc_config][:sign_no] }).compact

  doc = {
    transCode: 'SCS_Q000004', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: nonce_str32, # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: m.cmbc_config[:ecp_merchant_num],
    productCode: '10030011', # 需要去要下产品编码
    systemCode: '734', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: CmbcUtils.sign(data, m),
    body: CmbcUtils.encrypt(data)
  }
  # puts doc
  if m.cmbc_config[:ecp_pfx]
    response = HTTParty.post(m.cmbc_config[:ecp_url], body: doc, p12: File.read(PFX_FILE % m.id), p12_password: m.cmbc_config[:pfx_pwd])
  else
    response = HTTParty.post(m.cmbc_config[:ecp_url], body: doc)
  end
  resp = JSON.parse(response.body)

  if resp['respCode'] == '0000'
    body = CmbcUtils.decrypt(resp['body'], m)
    if CmbcUtils.verify(resp['sgntr'], body)
      data = Json(body)
      return data
    else
      Debug.log resp.merge(title: 'cmbc_query_trans_loop, verify fail')
      Pony.mail(
        :to      => 'support@pooul.cn',
        :subject => '分销易轮询验签失败',
        :body    => "分销易轮询验签失败, 环境: #{ MyEnv.config[:stage] }, 返回信息: #{ response }",
      )
      return {}
    end
  else
    Debug.log resp.merge(title: 'cmbc_query_trans_loop, respCode not 0000')
    Pony.mail(
      :to      => 'support@pooul.cn',
      :subject => '分销易轮询查询失败',
      :body    => "分销易轮询查询失败，respCode不等于0000, 环境: #{ MyEnv.config[:stage] }, 返回信息: #{ response }",
    )
    return {}
  end
end

def query
  m = MCH
  from = Time.current.yesterday.strftime('%Y%m%d')
  to = Time.current.strftime('%Y%m%d')

  cmbc_trans = cmbc_query_trans(from, to)

  cmbc_trans.each do |tran|
    # ac_no = tran[:postingText].to_s.match(/00\d{4}/).to_s
    explain = tran[:postingText].to_s.split(':').last.to_s # 20190905 改回冒号规则
    ac_no = explain[0, 6]
    if (ac_no =~ /^\d{6}$/) == 0
      # 差了时间，只有日期没法入账
      # trans_time = tran['transDate'] + ' ' + ("#{ tran['timestamp'][0, 2] }:#{ tran['timestamp'][2, 2] }:#{ tran['timestamp'][4, 2] }")
      # tran_at = Time.parse(trans_time).to_i
      # 20200306 add 转账时间取当前时间
      tran_at = Time.current - 10.minutes
      merchant = Merchant.where(platform_merchant_id: m.id, 'cmbc_yq.virtual_ac_no' => ac_no).first
      if merchant
        doc = {
          reqSeq: tran[:transSeqNo][0, 23],
          acntNo: m[:cmbc_config][:acnt_no],
          payeeAccName: nil,
          dcFlag: '2',
          tran_amount_fee: tran[:amount].to_d * 100,
          draweeAccNo: tran[:rcvAcctNumber],
          draweeAccName: tran[:rcvAcctName],
          draweePartyName: nil,
          postscript: tran[:postingText],
          payeeAccNo: merchant.dig(:cmbc_yq, :virtual_num),
          fundAcc: merchant.dig(:cmbc_yq, :virtual_num),
          merchant_id: merchant.id,
          platform_merchant_id: merchant.platform_merchant_id,
          tran_at: tran_at,
          notify_async: true,
          created_at: tran_at,
        }
        fund = CmbcFund.create! doc rescue nil
      else
        Debug.log(title: 'query_net_sliver2_err_merchant_nil', ac_no: ac_no, body: tran)
      end
    end
  end
end

query

# JASON_ENV="development" ruby query_net_sliver2.rb
# JASON_ENV="production" ruby query_net_sliver2.rb
# */20 * * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby query_net_sliver2.rb'
