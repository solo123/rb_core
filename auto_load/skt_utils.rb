# frozen_string_literal: true

module Ns
  module SktUtils

    SKT_PUBLIC_CERT = File.read(MyEnv[:skt_public_cert])

    module_function
    # 加密
    def encrypt(body)
      doc = { public_cert: SKT_PUBLIC_CERT, body: body.to_json }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/encrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 签名
    def sign(body, platform_merchant)
      doc = { merchant_id: platform_merchant._id.to_s + '_skt', key_pass: platform_merchant.skt_key_pass, body: body.to_json }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/sign', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 解密
    def decrypt(body, platform_merchant)
      doc = { merchant_id: platform_merchant._id.to_s + '_skt', key_pass: platform_merchant.skt_key_pass, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/decrypt', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 验签
    def verify(sgntr, body)
      doc = { public_cert: SKT_PUBLIC_CERT, sgntr: sgntr, body: body }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    #-------------

    # 开户
    def open_acc(merchant)
      now = Time.current
      pm = merchant.platform_merchant
      doc = {
        transCode: '816010002', # 交易码
        transType: '000010', # 交易类型，默认000010
        productCode: '10030057', # 产品编码，收款通默认10030057
        version: '02', # 版本号，默认02
        reqSeq: SecureRandom.hex(12), # 请求方流水号，规则：7位商户号 + 14交易时间（yyyyMMddHHmmss）+ 3位机器号 + 8位客户自定义序号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'), # 交易发起时间戳
        transDate: now.strftime('%Y%m%d'), # 发送方交易日期
        transTime: now.strftime('%H%M%S'), # 发送方交易时间
        charset: 'UTF-8', # 默认UTF-8
        merchantNum: pm[:skt_config][:ecp_merchant_num], # 商户号
        systemCode: '902', # 系统编号
        # sgntr: '', # 签名
      }
      data = {
        RequestBody: {
          channel: '1402', # 渠道号，不知道是否固定，待确定
          channelSerialNo: pm[:skt_config][:ecp_merchant_num] + SecureRandom.hex(17), # 渠道流水号，16位商户号+34位自定义流水号
          contractId: pm[:skt_config][:sign_no],
          fileFlag: '1',
          opFlag: '0', # 0 - 新增  1 - 修改  2 - 注销 默认新增
          inExtendData: '', # 扩展数据
          reqlist: [
            {
              chargeCode: merchant.try(:partner_mch_id).to_s.gsub(/\D+/, ''), # 缴款码，通过自定义编号转换，必须纯数字
              # chargerName: '', # 付款人名称，暂不支持
              # chargerAcct: '', # 付款人账号
              # chargerBankId: '', # 付款人开户行行号
            }
          ]
        }
      }
      doc[:sgntr] = sign(data, pm)
      doc[:body] = encrypt(data)
      url = pm[:skt_config][:ecp_url]
      response = HTTParty.post(url, body: doc, p12: File.read(PFX_FILE % (pm.id + '_skt')), p12_password: pm.skt_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      if resp['respStatus'] == 'S'
        body = decrypt(resp['body'], pm)
        puts '收款通开户返回报文'
        puts body
        if verify(resp['sgntr'], body)
          info = JSON.parse(body)
          # {"ResponseBody"=>{"code"=>"UNP00000", "type"=>"S", "message"=>"交易成功", "domain"=>"G08"}}
          if info['ResponseBody']['type'] == 'S'
            merchant.set skt_info: {
              fundAccName: pm[:skt_config][:ecp_account_name],
              fundAcc: merchant.try(:partner_mch_id).to_s.gsub(/\D+/, ''), # 这里是客户自定义的账号
            }
            { ret: true }
          else
            Debug.log info.merge(title: 'skt open_acc, returnType not S')
            { ret: false, errmsg: [info['ResponseBody']['type'], info['ResponseBody']['message']].compact_blank.join(',') }
          end
        else
          Debug.log body.merge(title: 'skt open_acc, verify fail')
          { ret: false, errmsg: '返回值验签不通过' }
        end
      else
        Debug.log resp.merge(title: 'skt open_acc, respStatus not S')
        { ret: false, errmsg: [resp['respStatus'], resp['respCode'], resp['respDesc']].compact_blank.join(',') }
      end
    end

  end
end
