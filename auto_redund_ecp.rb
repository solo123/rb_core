require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

require_rel %w[auto_load]

def fetch_ecp_list pm, now, page_size, page_no
  data = {
    accountNumber: pm.cmbc_config[:ecp_account_number],
    dateFrom: now.yesterday.strftime('%Y%m%d'),
    dateTo: now.strftime('%Y%m%d'),
    pageLines: page_size,
    pageNum: page_no
  }
  data = data.merge({ signNo: pm[:cmbc_config][:sign_no] }).compact

  doc = {
    transCode: 'SCS_Q000004', # 交易码
    transType: '000010', # 交易业务类型，固定000010
    version: '02',
    reqSeq: nonce_str32, # 请求方流水号
    reqTime: now.strftime('%Y%m%d%H%M%S%L'),
    transDate: now.strftime('%Y%m%d'),
    transTime: now.strftime('%H%M%S%L'),
    charset: 'UTF-8',
    merchantNum: pm.cmbc_config[:ecp_merchant_num],
    productCode: '10030011', # 需要去要下产品编码
    systemCode: '734', # 系统编号
    remark: '',
    reserve: '',
    reserve2: '',
    sgntr: CmbcUtils.sign(data, pm),
    body: CmbcUtils.encrypt(data)
  }
  # puts doc
  if pm.cmbc_config[:ecp_pfx]
    response = HTTParty.post(pm.cmbc_config[:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
  else
    response = HTTParty.post(pm.cmbc_config[:ecp_url], body: doc)
  end
  resp = JSON.parse(response.body)

  if resp['respCode'] == '0000'
    body = CmbcUtils.decrypt(resp['body'], pm)
    if CmbcUtils.verify(resp['sgntr'], body)
      data = Json(body)
      data[:list].map! do |d|
        d.merge!(platform_merchant_id: pm.id)
        cf = CmbcFund.where(reqSeq: /#{ d[:transSeqNo][0...23] }/).first
        if cf
          m = cf.try(:merchant)
          d.merge!({ is_cmbc_ecp: true })
          if m
            d.merge!({
              merchant_id: m.id,
              ecp_merchant_info: m.basic_info.merge(cmbc_info_fundAcc: m.dig(:cmbc_info, :fundAcc)),
              ecp_parent_info: m.parent.basic_info,
            })
          end
        elsif pm.cmbc_config[:match_bank_card] == 'yes' && (bk = BankCard.where(account_num: d[:rcvAcctNumber]).first)
          # 天创需求，需要根据入驻绑定银行卡来匹配，创建cmbc_fund
          m = bk.try(:merchant)
          d.merge!({ is_cmbc_ecp: true })
          if m
            d.merge!({
              merchant_id: m.id,
              ecp_merchant_info: m.basic_info.merge(cmbc_info_fundAcc: m.dig(:cmbc_info, :fundAcc)),
              ecp_parent_info: m.parent.basic_info,
            })
            # 创建cmbc_fund
            if CmbcFund.where(reqSeq: /#{ d[:transSeqNo][0...23] }/).first.blank?
              CmbcFund.create!({
                reqSeq: d[:transSeqNo],
                merchant_id: m.id,
                fundAcc: '',
                dcFlag: '2',
                tranDate: d[:transDate],
                tranTime: Time.now.strftime('%H%M%S%L'),
                draweeAccType: '',
                draweePartyId: '',
                draweePartyName: '',
                draweeAccNo: d[:draweeAccNo],
                draweeAccName: d[:rcvAcctName],
                currencyCategory: '',
                tran_amount_fee: d[:amount].to_s.to_cent,
                payeeAccType: '',
                payeePartyId: '',
                payeePartyName: '',
                payeeAccNo: '',
                payeeAccName: d[:payAcctName],
                postscript: '',
                summary: d[:postingText],
                merchantNum: pm.cmbc_config[:ecp_merchant_num],
                notify_async: true,
              })
            end
          end
        else
          d.merge!({ is_cmbc_ecp: false })
          # 欧派需求，普通入账也要发通知
          if pm.cmbc_config[:notify_comm_trans] == 'yes'
            next if er = EcpRedund.where(transSeqNo: d[:transSeqNo]).first
            notify_url = pm&.merchant_config.try(:ecp_notify_url)
            notify_url = pm&.dig(:cmbc_config, :ecp_notify_url) if notify_url.blank?
            tranTime = Time.now.strftime('%H%M%S%L')
            if notify_url.present?
              data = {
                reqSeq: d[:transSeqNo],
                reqSeq23: d[:transSeqNo][0...23],
                merchant_id: '',
                fundAcc: '',
                dcFlag: '',
                tranDate: d[:transDate],
                tranTime: tranTime,
                draweeAccType: '',
                draweePartyId: '',
                draweePartyName: '',
                draweeAccNo: d[:draweeAccNo],
                draweeAccName: d[:rcvAcctName],
                currencyCategory: '',
                tran_amount_fee: d[:amount].to_s.to_cent,
                payeeAccType: '',
                payeePartyId: '',
                payeePartyName: '',
                payeeAccNo: '',
                payeeAccName: d[:payAcctName],
                postscript: '',
                summary: d[:postingText],
                merchantNum: pm.cmbc_config[:ecp_merchant_num],
                tran_at: Time.strptime(d[:transDate] + tranTime, '%Y%m%d%H%M%S%L'),
                platform_merchant_id: pm.id,
              }
              doc = {
                url:          notify_url,
                jwt_str:      data.to_pooul_jwt,
                jwt_content:  data,
                cmbc_fund_id: nil,
                try_at:       Time.current + 30.minutes,
              }
              NotifyJob.Constget(:CmbcFund).push(doc) rescue nil
            end
          end
        end
        if er = EcpRedund.where(transSeqNo: d[:transSeqNo]).first
          er.update(d)
        else
          EcpRedund.create!(d)
        end
      end
      return data[:counts].to_i
    else
      Debug.log resp.merge(title: 'batch test006, verify fail')
      return 0
    end
  else
    Debug.log resp.merge(title: 'batch auto redund ecp test006, respCode not 00000')
    return 0
  end
end

Debug.log(title: 'auto_redund_ecp_start')
# 注意为ecp_redund添加索引
now = Date.current
page_size = 15
PlatformMerchant.where('cmbc_config.auto_redund' => 'yes').each do |pm|
  page_no = 1
  begin
    loop do
      counts = fetch_ecp_list(pm, now, page_size, page_no)
      page_count = (counts % page_size) > 0 ? ((counts / page_size) + 1) : (counts / page_size)
      if page_no < page_count
        page_no += 1
      else
        break
      end
    end
  rescue Exception => e
    Debug.log_ex($!, title: 'auto_redund_ecp_error', merchant_id: pm.id)
    next
  end
end
Debug.log(title: 'auto_redund_ecp_end')

# JASON_ENV="development" ruby auto_redund_ecp.rb
# */30 * * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby auto_redund_ecp.rb'
# JASON_ENV="production" ruby auto_redund_ecp.rb
# */30 * * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby auto_redund_ecp.rb'
