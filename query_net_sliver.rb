require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

def cmbc_query_trans(yq, from, to) #银企直联明细查询
  # result = cmbc_query_trans_loop(day, 0, 800)
  # puts result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo').count

  loop_num = 20
  cmbc_trans = []
  first_result = cmbc_query_trans_loop(yq, from, to, 0, (loop_num + 1))
  if first_result['CMBC']['responseHeader']['status']['code'] == '0' && first_result['CMBC']['responseHeader']['status']['message'] == 'ok'
    all_num = first_result['CMBC']['xDataBody']['allNum'].to_i
    # puts all_num
    if all_num > loop_num
      cmbc_trans = first_result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo')
      # 如果总数比我们设定的循环数要多，就开始循环获取剩余的数据
      (all_num / loop_num + 1).times do |i|
        next if i == 0
        new_result = cmbc_query_trans_loop(yq, from, to, (loop_num * i + 1), ((loop_num * (i + 1)) + 1))
        info = new_result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo')
        if info.present?
          info = info.is_a?(Hash) ? [info] : info.to_a
          cmbc_trans += info
        end
      end
    else
      info = first_result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo')
      cmbc_trans = info.is_a?(Hash) ? [info] : info.to_a
    end
  end
  # puts cmbc_trans.count
  cmbc_trans
end

def cmbc_query_trans_loop(yq, from, to, start_no, end_no) #银企直联明细查询 循环
  builder = Nokogiri::XML::Builder.new(:encoding => "GB2312") do |xml|
    xml.CMBC(:header => "100", :version => "100", :security => "none", :lang => "chs", :trnCode => "qryDtl") {
      xml.requestHeader {
        xml.dtClient Time.current.strftime("%Y%m%d%H%M%S")
        xml.clientId yq[:client_id]
        xml.userId yq[:user_id]
        xml.userPswd yq[:user_password]
        xml.language "chs"
        xml.appId "nsbdes"
        xml.appVer "201"
      }
      xml.xDataBody {
        xml.trnId Time.current.strftime("%Y%m%d%H%M%S")
        xml.cltcookie
        xml.acntNo yq[:acnt_no]
        xml.dateFrom from
        xml.dateTo to
        xml.startNo start_no
        xml.endNo end_no
        xml.typeCode "0"
      }
    }
  end

  begin
    response = HTTParty.post("#{ yq[:auth_url] }/eweb/b2e/connect.do", body: builder.to_xml)
  rescue Exception => e
    # op = -> {
    #   Pony.mail(
    #     :to      => 'support@pooul.cn',
    #     :subject => '银企直连连接失败',
    #     :body    => "拉取智能账簿失败, 环境: #{ MyEnv.config[:stage] }, 错误信息: #{ e.message }",
    #   )
    # }

    # cb = ->(*_args) { 'succ' }
    # eb = ->(ex) { 'fail' }

    # EM.defer op, cb, eb
    Pony.mail(
      :to      => 'support@pooul.cn',
      :subject => '银企直连连接失败',
      :body    => "拉取智能账簿失败, 环境: #{ MyEnv.config[:stage] }, 错误信息: #{ e.message }",
    )
  end
  response_body = response.body.sub('<?xml version="1.0" encoding="GB2312"?>', '<?xml version="1.0" encoding="GBK"?>')

  xml_response = Hash.from_xml(response_body)

  # response = HTTParty.post("#{ yq[:auth_url] }/eweb/b2e/connect.do", body: builder.to_xml)
  # response_body = response.body.sub('<?xml version="1.0" encoding="GB2312"?>', '<?xml version="1.0" encoding="GBK"?>')

  # xml_response = Hash.from_xml(response_body)
end

YQ_CMBC_Dicts = {
  svrId: 'reqSeq',
  virtual_num: 'payeeAccNo',
  acntName: 'payeeAccName',
  type: 'dcFlag',
  amount: 'tran_amount_fee',
  opAcntNo: 'draweeAccNo',
  opAcntName: 'draweeAccName',
  opBankName: 'draweePartyName',
  explain: 'postscript',
  # virtual_num: 'fundAcc',
}

def query
  stage = MyEnv.config[:stage]
  merchant_id = stage == 'production' ? '6745533341896431' : '6795143518689787'
  pm = Merchant.find(merchant_id)
  yq = pm.yq_config

  # from = Date.parse(@t[:from])
  # to = Date.parse(@t[:to])
  from = Time.current.yesterday.to_date
  to = Time.current.to_date

  cmbc_trans = cmbc_query_trans(yq, from, to)
  puts cmbc_trans.count

  cmbc_trans.each do |tran|
    next if tran['type'] == 1
    explain = tran['explain'].to_s.split(':').last.to_s # 20190905 改回冒号规则
    ac_no = explain[0, 6]
    # 20190823 智能账簿有更新explain规则
    # ac_no = tran['explain'].to_s.match(/00\d{4}/).to_s
    # puts ac_no
    # puts (ac_no =~ /^\d{6}$/) == 0
    if (ac_no =~ /^\d{6}$/) == 0
      trans_time = tran['actDate'] + ' ' + ("#{ tran['timestamp'][0, 2] }:#{ tran['timestamp'][2, 2] }:#{ tran['timestamp'][4, 2] }")
      tran_at = Time.parse(trans_time).to_i
      merchant = Merchant.where(platform_merchant_id: pm._id, 'cmbc_yq.virtual_ac_no' => ac_no).first
      if merchant
        doc = {
          reqSeq: tran['svrId'],
          acntNo: yq[:acnt_no],
          payeeAccName: nil,
          dcFlag: tran['type'],
          tran_amount_fee: tran['amount'].to_d * 100,
          draweeAccNo: tran['opAcntNo'],
          draweeAccName: tran['opAcntName'],
          draweePartyName: tran['opBankName'],
          postscript: tran['explain'],
          payeeAccNo: merchant.dig(:cmbc_yq, :virtual_num),
          fundAcc: merchant.dig(:cmbc_yq, :virtual_num),
          merchant_id: merchant._id,
          platform_merchant_id: merchant.platform_merchant_id,
          tran_at: tran_at,
          notify_async: true,
          created_at: tran_at,
        }
        fund = CmbcFund.create! doc rescue nil
      else
        Debug.log(title: 'query_net_sliver_err', ac_no: ac_no, body: tran)
      end
    end
  end
end

query

# JASON_ENV="production" ruby query_net_sliver.rb
# */20 * * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby query_net_sliver.rb'
