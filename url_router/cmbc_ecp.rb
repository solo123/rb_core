# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_CmbcEcp < AppBase
    # include CmbcUtils

    before do
      login_required!
    end

    # 直销账簿实体账户明细查询
    get '/acct_fund_detail' do
      pm = poc_merchant
      now = Time.current
      data = {
        customerSignId: pm.zxzb_config[:sign_no],
        acctNo: pm.zxzb_config[:ecp_account_number],
        dateFrom: params[:date_start],
        dateTo: params[:date_end],
        pageSize: params[:page_size],
        currentPage: params[:page_no]
      }
      doc = {
        transCode: 'EIST_Q01000302', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: nonce_str, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.zxzb_config[:ecp_merchant_num],
        productCode: '', # 需要去要下产品编码
        systemCode: '911', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: ZxzbUtils.sign(data, pm),
        body: ZxzbUtils.encrypt(data)
      }
      # puts '实账户资金明细查询请求报文'
      # puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      # puts '实账户资金明细查询返回报文'
      # puts resp

      if resp['respCode'] == '0000'
        body = ZxzbUtils.decrypt(resp['body'], pm)
        if ZxzbUtils.verify(resp['sgntr'], body)
          data = Json(body)
          data[:resultList].map! do |d|
            cf = CmbcFund.where(reqSeq: /#{ d[:transSeqNo][0...23] }/).first
            if cf
              m = cf.try(:merchant)
              d.merge!({ is_zxzb: true })
              d.merge!({ zxzb_merchant_info: m.basic_info.merge(zxzb_info_fundAcc: m.dig(:zxzb_info, :fundAcc)) }) if m
            else
              d.merge!({ is_zxzb: false })
            end
          end
          halt_ok data: data
        else
          Debug.log resp.merge(title: 'zxzb acct_fund_detail, verify fail')
          halt_err :acct_fund_detail_verify_fail
        end
      else
        Debug.log resp.merge(title: 'zxzb acct_fund_detail, respCode not 00000')
        halt_err resp['respCode'], msg: "#{resp['respCode']}, #{resp['respDesc']}", debug: {data: data, doc: doc}
      end
    end

    #?merchant_id=#{merchant_id，仅为平台商户编号}&date_start=#{起始日期，如：20180723，}
    # ，如：20180723}&date_end=#{结束日期，如：20180724}&page_size=#{默认为20条}&page_num=#{第几页}
    get '/fund_details' do
      m = poc_merchant
      halt_err :platform_merchant_only unless m.platform_merchant?
      halt_err :cmbc_config_absent unless m.cmbc_config

      privs_required! m, 'Bill/r'

      now = Time.current
      data = {
        accountNumber: m.cmbc_config[:ecp_account_number],
        dateFrom: params[:date_start],
        dateTo: params[:date_end],
        pageLines: params[:page_size],
        pageNum: params[:page_no]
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
          data[:list].map! do |d|
            cf = CmbcFund.where(reqSeq: /#{ d[:transSeqNo][0...23] }/).first
            if cf
              m = cf.try(:merchant)
              d.merge!({ is_cmbc_ecp: true })
              d.merge!({ ecp_merchant_info: m.basic_info.merge(cmbc_info_fundAcc: m.dig(:cmbc_info, :fundAcc)) }) if m
            else
              d.merge!({ is_cmbc_ecp: false })
            end
          end
          halt_ok data: data
        else
          Debug.log resp.merge(title: 'test006, verify fail')
          halt_err :test006_verify_fail
        end
      else
        Debug.log resp.merge(title: 'get "/fund_details", respCode not 00000')
        halt_err resp['respCode'], msg: "#{resp['respCode']}, #{resp['respDesc']}", debug: {data: data, doc: doc}
      end
    end

    # 查询冗余的分销易流水
    post '/ecp_redunds/search' do
      pm = Merchant.find(params[:merchant_id])
      halt_err :platform_merchant_only unless pm.platform_merchant?
      halt_err :cmbc_config_absent unless pm.cmbc_config

      qable = EcpRedund.where(platform_merchant_id: pm.id)
      if @t && @t[:merchant_id]
        tm = Merchant.find(@t[:merchant_id])
        tmids = tm.descendant_ids << tm.id
        qable = qable.in(merchant_id: tmids)
      end
      qable = qable.gte(transDate: params[:date_start].to_date) if params[:date_start]
      qable = qable.lte(transDate: params[:date_end].to_date) if params[:date_end]

      halt_ok data: page(qable)
    end

    EXPORT_ECP_REDUNDS = {
      trade_at:           '交易日期',
      total_fee:          '金额',
      transSeqNo:         '银行流水',
      isCredit:           '类型',
      rcvAcctNumber:      '对方账户',
      rcvAcctName:        '对方姓名',
      is_cmbc_ecp:        '分销易子账簿流水',
      partner_mch_id:     '自定义编号',
      parent_short_name:  '父级商户名称',
      short_name:         '商户简称',
      cmbc_info_fundAcc:  '分销易子账簿账号',
    }

    # 导出冗余的分销易流水
    post '/ecp_redunds/export' do
      pm = Merchant.find(params[:merchant_id])
      halt_err :platform_merchant_only unless pm.platform_merchant?
      halt_err :cmbc_config_absent unless pm.cmbc_config

      qable = EcpRedund.where(platform_merchant_id: pm.id)
      if @t && @t[:merchant_id]
        tm = Merchant.find(@t[:merchant_id])
        tmids = tm.descendant_ids << tm.id
        qable = qable.in(merchant_id: tmids)
      end
      qable = qable.gte(transDate: params[:date_start].to_date) if params[:date_start]
      qable = qable.lte(transDate: params[:date_end].to_date) if params[:date_end]

      fn = "exports/#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "分销易流水") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_ECP_REDUNDS.values
          # 20201019 add 添加导出title前要将商户字眼全部换掉
          it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
          title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_ECP_REDUNDS.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          qable.each do |d|
            data = [
              d.transDate,
              d.amount,
              d.transSeqNo,
              (d.isCredit == 'X' ? '收入' : '支出'),
              d.rcvAcctNumber,
              d.rcvAcctName,
              (d.is_cmbc_ecp ? '是' : '否'),
              d.dig(:ecp_merchant_info, :partner_mch_id),
              d.dig(:ecp_parent_info, :business_short_name),
              d.dig(:ecp_merchant_info, :business_short_name),
              d.dig(:ecp_merchant_info, :cmbc_info_fundAcc),
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end

      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 子账号交易明细分页查询
    post '/sub_fund_details' do
      m = Merchant.find(params[:merchant_id])
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      doc = CmbcUtils.sub_fund_details(m, @t, params)
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: p['body']#, debug_doc: doc
    end

  end
end
