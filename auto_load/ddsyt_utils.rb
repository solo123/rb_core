# frozen_string_literal: true

module Ns
  module DdsytUtils

    DDSYT_PUBLIC_CERT = File.read(MyEnv[:ddsyt_public_cert])

    module_function
    # 加密
    def encrypt(body)
      doc = { public_cert: DDSYT_PUBLIC_CERT, body: body.to_json }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/encrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 签名
    def sign(body, platform_merchant)
      doc = { merchant_id: platform_merchant._id, key_pass: platform_merchant.ddsyt_key_pass, body: body.to_json }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/sign', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 解密
    def decrypt(body, platform_merchant)
      doc = { merchant_id: platform_merchant._id, key_pass: platform_merchant.ddsyt_key_pass, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 验签
    def verify(sgntr, body)
      doc = { public_cert: DDSYT_PUBLIC_CERT, sgntr: sgntr, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    #-------------

    # 开户
    def open_acc(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      data = {
        platformId: pm[:ddsyt_config][:ecp_merchant_num],
        merchantNo: pm[:ddsyt_config][:sign_no],
        merSerialNo: SecureRandom.hex(16),
        operType: '01',
        partnerName: merchant.id,
        accName: '开户联系人',
        phoneId: '13088888888',
      }
      doc = { sign: sign(data, pm), body: data.to_json }
      puts '开户请求报文'
      puts doc
      params = {
        businessContext: encrypt(doc),
      }
      url = pm[:ddsyt_config][:ecp_url] + '/bill/samPayerSubAcctManage.do'
      response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })
      resp = JSON.parse(response.body)
      if resp['gateReturnType'] == 'S'
        body = decrypt(resp['businessContext'], pm)
        body = JSON.parse(body)
        puts '开户返回报文'
        puts body
        if verify(body['sign'], body['body'])
          info = JSON.parse(body['body'])
          if info['returnType'] == 'S'
            merchant.set ddsyt_info: {
              fundAccName: pm[:ddsyt_config][:ecp_account_name],
              fundAcc: info['accNo'],
            }
            { ret: true }
          else
            Debug.log info.merge(title: 'ddsyt open_acc, returnType not S')
            { ret: false, errmsg: [info['returnCode'], info['returnMessage']].compact_blank.join(',') }
          end
        else
          Debug.log body.merge(title: 'ddsyt open_acc, verify fail')
          { ret: false, errmsg: '返回值验签不通过' }
        end
      else
        Debug.log resp.merge(title: 'ddsyt open_acc, gateReturnType not S')
        { ret: false, errmsg: [resp['gateReturnCode'], resp['gateReturnMessage']].compact_blank.join(',') }
      end
    end

    # 子账簿间转账
    def trans(pm, out_acc, out_name, in_acc, in_name, amount, remark)
      now = Time.current
      data = {
        platformId: pm[:ddsyt_config][:ecp_merchant_num],
        merchantNo: pm[:ddsyt_config][:sign_no],
        merSerialNo: SecureRandom.hex(16),
        draweeAccNo: out_acc,
        draweeAccName: out_name,
        payeeAccNo: in_acc,
        payeeAccName: in_name,
        tranAmount: amount,
        summary: remark,
      }
      doc = { sign: sign(data, pm), body: data.to_json }
      puts '子账簿间转账请求报文'
      puts doc
      params = {
        businessContext: encrypt(doc),
      }
      url = pm[:ddsyt_config][:ecp_url] + '/bill/samAcctTransAcct.do'
      response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })
      resp = JSON.parse(response.body)
      if resp['gateReturnType'] == 'S'
        body = decrypt(resp['businessContext'], pm)
        body = JSON.parse(body)
        puts '子账簿间转账返回报文'
        puts body
        if verify(body['sign'], body['body'])
          info = JSON.parse(body['body'])
          if info['returnType'] == 'S'
            { ret: true, seq: info['draweeSeq'] }
          else
            Debug.log info.merge(title: 'ddsyt trans, returnType not S')
            { ret: false, errmsg: [info['returnCode'], info['returnMsg']].compact_blank.join(',') }
          end
        else
          Debug.log body.merge(title: 'ddsyt trans, verify fail')
          { ret: false, errmsg: '返回值验签不通过' }
        end
      else
        Debug.log resp.merge(title: 'ddsyt trans, gateReturnType not S')
        { ret: false, errmsg: [resp['gateReturnCode'], resp['gateReturnMessage']].compact_blank.join(',') }
      end
    end

    # 查询余额
    def query_balance(pm, acc)
      now = Time.current
      data = {
        platformId: pm[:ddsyt_config][:ecp_merchant_num],
        merchantNo: pm[:ddsyt_config][:sign_no],
        merSerialNo: SecureRandom.hex(16),
        accType: '00',
        accNo: acc,
        pageNo: '1',
        pageSize: '10',
      }
      doc = { sign: sign(data, pm), body: data.to_json }
      puts '查询余额请求报文'
      puts doc
      params = {
        businessContext: encrypt(doc),
      }
      url = pm[:ddsyt_config][:ecp_url] + '/bill/samQryBalance.do'
      response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })
      resp = JSON.parse(response.body)
      if resp['gateReturnType'] == 'S'
        body = decrypt(resp['businessContext'], pm)
        body = JSON.parse(body)
        puts '查询余额返回报文'
        puts body
        if verify(body['sign'], body['body'])
          info = JSON.parse(body['body'])
          if info['returnType'] == 'S'
            list = JSON.parse(info['acctList'])
            list[0]['balance']
          else
            Debug.log info.merge(title: 'ddsyt query_balance, returnType not S')
            { ret: false, errmsg: [info['returnCode'], info['returnMessage']].compact_blank.join(',') }
          end
        else
          Debug.log body.merge(title: 'ddsyt query_balance, verify fail')
          { ret: false, errmsg: '返回值验签不通过' }
        end
      else
        Debug.log resp.merge(title: 'ddsyt query_balance, gateReturnType not S')
        { ret: false, errmsg: [resp['gateReturnCode'], resp['gateReturnMessage']].compact_blank.join(',') }
      end
    end

    # 获取回执单
    def trans_receipt(pm, tr)
      now = Time.current
      data = {
        platformId: pm[:ddsyt_config][:ecp_merchant_num],
        merchantNo: pm[:ddsyt_config][:sign_no],
        merSerialNo: SecureRandom.hex(16),
        startDate: tr.tran_date.strftime('%Y%m%d'),
        endDate: tr.tran_date.strftime('%Y%m%d'),
        accNo: tr.acc,
        detSeq: tr.seq,
      }
      doc = { sign: sign(data, pm), body: data.to_json }
      puts '获取回执单请求报文'
      puts doc
      params = {
        businessContext: encrypt(doc),
      }
      url = pm[:ddsyt_config][:ecp_url] + '/bill/samTransReceipt.do'
      response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })
      resp = JSON.parse(response.body)
      if resp['gateReturnType'] == 'S'
        body = decrypt(resp['businessContext'], pm)
        body = JSON.parse(body)
        puts '获取回执单返回报文'
        puts body
        if verify(body['sign'], body['body'])
          info = JSON.parse(body['body'])
          if info['returnType'] == 'S'
            info['elReceipt']
          else
            Debug.log info.merge(title: 'ddsyt trans_receipt, returnType not S')
            { ret: false, errmsg: [info['returnCode'], info['returnMessage']].compact_blank.join(',') }
          end
        else
          Debug.log body.merge(title: 'ddsyt trans_receipt, verify fail')
          { ret: false, errmsg: '返回值验签不通过' }
        end
      else
        Debug.log resp.merge(title: 'ddsyt trans_receipt, gateReturnType not S')
        { ret: false, errmsg: [resp['gateReturnCode'], resp['gateReturnMessage']].compact_blank.join(',') }
      end
    end

    # 为子账户绑定入金卡
    def bind merchant, bk_id, bind_type, open_type
      now = Time.current
      pm = merchant.platform_merchant
      bk = BankCard.find(bk_id)
      data = {
        customerSignId: pm[:zxzb_config][:sign_no],
        vacctNo: merchant[:zxzb_info][:fundAcc],
        operType: open_type, # 1-新增绑卡；2-修改绑卡；3-解除绑卡
        bindAcctNo: bk[:account_num],
        bindAcctName: bk[:owner_name],
      }
      doc = {
        transCode: 'EIST_T01000410', # 交易码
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
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      # puts '绑卡请求报文'
      # puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      # puts '绑卡返回报文'
      # puts resp
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          if open_type.to_s == '3'
            merchant.update('zxzb_info.bank_card_id' => '')
          else
            merchant.update('zxzb_info.bank_card_id' => bk_id)
          end
        else
          Debug.log resp.merge(title: 'zxzb bind, verify fail')
        end
      else
        Debug.log resp.merge(title: 'zxzb bind, respCode not 0000')
      end
      {req_doc: doc, resp_doc: resp}
    end

    # 实体账号资金明细查询
    def acct_fund_detail(pm, data)
      now = Time.current
      # data = {
      #   customerSignId: '',
      #   acctNo: '672043601',
      #   dateFrom: '20180710',
      #   dateTo: '20180711',
      #   pageSize: '20',
      #   currentPage: '1'
      # }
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
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      puts '实账户资金明细查询请求报文'
      puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      puts '实账户资金明细查询返回报文'
      puts resp
      if resp['respCode'] == '0000'
        body = decrypt(resp['body'], pm)
        if verify(resp['sgntr'], body)
          resp['body']
        else
          Debug.log resp.merge(title: 'zxzb acct_fund_detail, verify fail')
        end
      else
        Debug.log resp.merge(title: 'zxzb acct_fund_detail, respCode not 00000')
      end

      resp
    end

    # 销户
    def close(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      data = {
        vacctNo: merchant.zxzb_info[:fundAcc],
        customerSignId: pm[:zxzb_config][:sign_no]
      }
      doc = {
        transCode: 'EIST_T01000402', # 交易码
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
        sgntr: sign(data, pm),
        body: encrypt(data)
      }
      puts '销户请求报文'
      puts doc
      response = HTTParty.post(pm[:zxzb_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      puts '销户返回报文'
      puts resp
      if resp['respCode'] == '0000'
        merchant.partial_update zxzb_info: { closed: true }
        merchant.reload
      else
        Debug.log resp.merge(title: 'zxzb close, respCode not 0000')
      end
      { req_doc: doc, resp_doc: resp }
    end

  end
end
