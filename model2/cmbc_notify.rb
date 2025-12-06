# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class CmbcNotify
    include Mongoid::MyDbTools
    #include Mongoid::Timestamps

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
    field :reqSeq, type: String
    # cmbc_fund 里面做了去重了，这里就不要了
    # validates_presence_of :reqSeq
    # index_unique :reqSeq
    # belongs_to :platform_merchant, index: true, inverse_of: nil?

    # SCS_N000001 余额变动通知
    # SCS_N000008 客户信息变更通知
    def write_to_cmbc_fund
      return unless self[:transCode] == 'SCS_N000001'
      m = Merchant.find_by('cmbc_config.ecp_merchant_num' => self[:merchantNum])
      str = CmbcUtils.decrypt(self[:body], m)

      if CmbcUtils.verify(self[:sgntr], str)
        body = Json(str)
        if /^\d{16}$/.match(body[:clientId]) # 普通转账
          CmbcFund.create! body.rename_keys(clientId: 'merchant_id') + self.slice(:reqSeq, :merchantNum)
        else
          if (o = PayOrder.where(_id: body[:clientId]).first).present? # 转账支付
            merchant_id = o.merchant_id
            CmbcFund.create! body.rename_keys(clientId: 'pay_order_id') + self.slice(:reqSeq, :merchantNum) + { merchant_id: merchant_id }
          elsif /^\d{16}-co$/.match(body[:clientId]) # 应收账单，一入驻商户一账号模式
            CmbcFund.create! body.merge(merchant_id: body[:clientId][0, 16], is_credit_order: true) + self.slice(:reqSeq, :merchantNum)
          else # 应收账单，一账单一账号模式
            o = CreditOrder.where(_id: body[:clientId]).first
            merchant_id = o.merchant_id
            CmbcFund.create! body.rename_keys(clientId: 'credit_order_id') + self.slice(:reqSeq, :merchantNum) + { merchant_id: merchant_id }
          end
        end
      else
        app_raise :cmbc_verify_fail
      end
    end

    # 直销账簿写入
    def zxzb_write_to_cmbc_fund
      return unless self[:transCode] == 'EIST_N01000401'
      m = Merchant.find_by('zxzb_config.ecp_merchant_num' => self[:merchantNum])
      str = ZxzbUtils.decrypt(self[:body], m)

      if ZxzbUtils.verify(self[:sgntr], str)
        body = Json(str)
        # puts body
        if /^\d{16}$/.match(body[:vacctNo]) # 普通转账
          tm = m.descendants.where('zxzb_info.fundAcc' => body[:vacctNo]).first
          if tm.present?
            CmbcFund.create! body.rename_keys({
              vacctNo: 'fundAcc',
              transFlowNo: 'reqSeq',
              transDate: 'tranDate',
              transTime: 'tranTime',
              draweeAcctNo: 'draweeAccNo',
              draweeAcctName: 'draweeAccName',
              payeeAcctNo: 'payeeAccNo',
              payeeAcctName: 'payeeAccName',
            }) + self.slice(:merchantNum) + { merchant_id: tm.id, channel_type: 'minsheng_zxzb' }
          end
        end
      else
        app_raise :cmbc_verify_fail
      end
    end

    # {
    #   "tranTime"=>"180424731",
    #   "summary"=>"订单收银台入账9902000305386989",
    #   "tranDate"=>"20211102",
    #   "transAmount"=>"200.00",
    #   "detSeq"=>"359739386131530921476005443E30A2",
    #   "draweePartyName"=>"中国民生银行",
    #   "postscript"=>"",
    #   "draweeAccName"=>"卞敏峰",
    #   "platformId"=>"3300000600016352",
    #   "draweeAccNo"=>"6226220121381155",
    #   "balance"=>"520.00",
    #   "accNo"=>"9902000305386989",
    #   "channelSerialNo"=>"SAM-90813801635224800123E30A2202111021805275760080",
    #   "payPaymentPath"=>"0075",
    #   "merchantNo"=>"01202110291122480012",
    #   "draweePartyId"=>"305100000013"
    # }
    # 订单收银台写入
    def ddsyt_write_to_cmbc_fund
      m = Merchant.find(self[:merchant_id])
      context = DdsytUtils.decrypt(self[:context], m)
      context = Json(context)
      if DdsytUtils.verify(context[:sign], context[:body])
        body = Json(context[:body])
        puts '订单收银台报文内容'
        puts body
        tm = m.descendants.where('ddsyt_info.fundAcc' => body[:accNo]).first
        if tm.present?
          CmbcFund.create! body.rename_keys({
            accNo: 'fundAcc',
            detSeq: 'reqSeq',
            transAmount: 'tranAmount',
          }) + { merchant_id: tm.id, channel_type: 'minsheng_ddsyt' }
        end
      else
        app_raise :cmbc_verify_fail
      end
    end

    # {
    #   "RequestBody"=>{
    #     "summary"=>"111111#",
    #     "productId"=>"036001816063000076",
    #     "channel"=>"1216",
    #     "payeeAccName"=>"袁洋八",
    #     "originatePartyId"=>"0001",
    #     "dcFlag"=>"2",
    #     "tranTime"=>"111146078",
    #     "merNo"=>"3300000800010041",
    #     "payeeAccNo"=>"111111",
    #     "domain"=>"816",
    #     "originateTellerId"=>"X565000001",
    #     "channelSerialNo"=>"81601202203140000810001902264001",
    #     "contractId"=>"01202109271531400000",
    #     "tranDate"=>"20220314",
    #     "payeePartyId"=>"3305",
    #     "tranAmount"=>"15.15",
    #     "inExtendData"=>"vacctbal=0.00|",
    #     "payeePartyName"=>"中国民生银行股份有限公司长春长影支行",
    #     "channelDate"=>"20220314",
    #     "payeeAccType"=>"0"
    #   }
    # }
    # 收款通写入
    def skt_write_to_cmbc_fund
      return unless self[:transCode] == '902010008'
      m = Merchant.find_by('skt_config.ecp_merchant_num' => self[:merchantNum])
      str = SktUtils.decrypt(self[:body], m)
      puts '收款通通知报文'
      puts str

      if SktUtils.verify(self[:sgntr], str)
        body = Json(str)
        tm = m.descendants.where('skt_info.fundAcc' => body[:RequestBody][:payeeAccNo]).first
        if tm.present?
          CmbcFund.create! body[:RequestBody].rename_keys({
            payeeAccNo: 'fundAcc',
          }) + self.slice(:reqSeq, :merchantNum) + { merchant_id: tm.id, channel_type: 'minsheng_skt' }
        end
      else
        app_raise :cmbc_verify_fail
      end
    end

    # 苏宁接收小额打款处理
    def snb_pay_verify_update_mch
      pm = Merchant.find(self[:merchant_id])
      secret_key = SnbUtils.decrypt_key(self[:secretKey], pm)
      payload = SnbUtils.decrypt(self[:payload], secret_key)
      payload = JSON.parse(payload).deep_symbolize_keys
      if SnbUtils.verify(self.slice(:algorithm, :charset, :instanceId, :pushType, :secretKey, :serialNo, :timestamp).merge(payload), self[:signature], pm)
        tm = pm.descendants.where('snb_info.channelSerialNo' => payload[:orgReqJnno]).first
        tm.partial_update('snb_info.reqDate' => payload[:orgReqDate]) if tm.present?
      else
        app_raise :snb_pay_verify_verify_fail
      end
    end

    # 苏宁入金通知写入
    def snb_fund_write_to_cmbc_fund
      pm = Merchant.find(self[:merchant_id])
      secret_key = SnbUtils.decrypt_key(self[:secretKey], pm)
      payload = SnbUtils.decrypt(self[:payload], secret_key)
      payload = JSON.parse(payload).deep_symbolize_keys
      puts '苏宁入金通知报文内容'
      puts payload
      if SnbUtils.verify(self.slice(:algorithm, :charset, :instanceId, :pushType, :secretKey, :serialNo, :timestamp).merge(payload), self[:signature], pm)
        tm = pm.descendants.where('snb_info.acctNbr' => payload[:acctNbr]).first
        if payload[:acctNbr] && tm.present?
          CmbcFund.create! payload.rename_keys({
            acctNbr: 'fundAcc',
            txnSeqNo: 'reqSeq',
            transAmt: 'tranAmount',
            memo: 'postscript',
            relAcctNbr: 'draweeAccNo',
            relAcctName: 'draweeAccName',
            relBankNo: 'draweePartyId',
            relBankName: 'draweePartyName',
          }) + { merchant_id: tm.id, tran_at: Time.strptime(payload[:tradeTime], '%Y%m%d%H%M%S'), channel_type: 'snb_plat' }
        else
          Debug.log(title: 'snb_info_acctNbr_is_empty', payload: payload)
        end
      else
        app_raise :snb_verify_fail
      end
    end

    # 苏宁生态资金入金通知写入
    def stzj_fund_write_to_cmbc_fund
      secret_key = StzjUtils.decrypt_key(self[:secretKey])
      payload = StzjUtils.decrypt(self[:payload], secret_key)
      payload = JSON.parse(payload).deep_symbolize_keys
      puts '苏宁生态资金入金通知报文内容'
      puts payload
      if StzjUtils.verify(self.slice(:algorithm, :charset, :instanceId, :pushType, :secretKey, :serialNo, :timestamp).merge(payload), self[:signature])
        tm = Merchant.where('stzj_info.acctNbr' => payload[:acctNbr]).first
        if payload[:acctNbr] && tm.present?
          CmbcFund.create! payload.rename_keys({
            acctNbr: 'fundAcc',
            txnSeqNo: 'reqSeq',
            transAmt: 'tranAmount',
            memo: 'postscript',
            relAcctNbr: 'draweeAccNo',
            relAcctName: 'draweeAccName',
            relBankNo: 'draweePartyId',
            relBankName: 'draweePartyName',
          }) + { merchant_id: tm.id, tran_at: Time.strptime(payload[:tradeTime], '%Y%m%d%H%M%S'), channel_type: 'snb_stzj' }
        else
          Debug.log(title: 'stzj_info_acctNbr_is_empty', payload: payload)
        end
      else
        app_raise :snb_stzj_verify_fail
      end
    end

    # 接收对账文件成功
    def write_to_cmbc_file
      app_raise 'transCode_error' unless self[:transCode] == '73402FTNC'
      m = Merchant.find_by('cmbc_config.ecp_merchant_num' => self[:merchantNum])
      str = CmbcUtils.decrypt(self[:body], m)

      app_raise 'cmbc_file_notify_verify_fail' unless CmbcUtils.verify(self[:sgntr], str)
      val = Json(str)


      # # 从中台服务器把加密文件取过来
      # move1 = system("scp root@172.18.183.146:/home/sftpuser1/upload/#{ val[:fileDate] }/#{ val[:fileName] } /js/websites/data/ecp_bills/#{ val[:fileName] }")
      # return 'cmbc_file_move1_fail' unless move1
      # # 转至java解密那台服务器上去才能做解密
      # move2 = system("scp /js/websites/data/ecp_bills/#{ val[:fileName] } root@#{ MyEnv.config[:java_tool_ip] }:/home/sftpuser1/download/#{ val[:fileName] }")
      # return 'cmbc_file_move2_fail' unless move2
      # # 对文件做解密的工作并验签
      # base_name = val[:fileName].split('.')[0]
      # return 'cmbc_file_verify_fail' unless CmbcUtils.decrypt_file(base_name, m)
      # # 解密验签成功后将明文文件转移至本服务器
      # move3 = system("scp root@#{ MyEnv.config[:java_tool_ip] }:/home/sftpuser1/download/#{ base_name }.csv /js/websites/data/ecp_bills/#{ base_name }.csv")
      # return 'cmbc_file_move3_fail' unless move3


      # 验证是否在本服务器上有收到这个文件
      app_raise 'cmbc_file_not_exist' unless File.exist?("#{ CmbcUtils::SFTP_FILE_DIR }#{ val[:fileDate] }/#{ val[:fileName] }")
      # 解密验签
      base_name = val[:fileName].split('.')[0]
      b_name = val[:fileDate] + '/' + base_name
      app_raise 'cmbc_file_verify_fail' unless CmbcUtils.decrypt_file(b_name, m)

      # 创建cmbc_file记录
      real_m = Merchant.find_by('cmbc_config.sign_no' => base_name.split('_')[0]) # 因为新增了签约编码，需要从这里最终确定平台商户
      CmbcFile.create! val.rename_keys(fileDate: 'file_date', fileName: 'file_name') + {
        base_name: base_name,
        platform_merchant_id: real_m.id
      }
      # 返回nil代表成功
      # nil
    end

  end
end

__END__
{
              "_id" => 1,
             "body" => "MIICyAYKKoEcz1UGAQQCA6CCArgwggK0AgECMYGdMIGaAgECgBQ0Kx7KpTN0MmPCPw6aJ0eJ4A8cyTANBgkqgRzPVQGCLQMFAARwBiGwM3yqF/1mdvS9nwQVHHDT36qKkWTuCK1a6e0UgTG4t3eHXC6stoPQaqiTj8bfA/xeRM4E1YBm7xwkTtcot+NmlLd3KBeCPkNl4OdTdfnAniDVisTvuH25ehv5vPABd6uzOhqFurSaJLs2Kv/gsTCCAg0GCiqBHM9VBgEEAgEwGwYHKoEcz1UBaAQQogr2j9k0g9uFCtwWj+ywzICCAeCeNp+3SeILcXJpdoY7dh/JAS7SJkX7tM+ZHuvIr0tciE7MviIvkha/rExEEccdLdE52ySkX5l+POfcBgHzeS2ZdN/wYYeB8RvcCHc3docpUX9Vw90sPa5KYcSmqZQaHbP+Od1P47gqImYKJCS5pljsjKDLdRRBRftP5V3LHWN/m92h3Vz/QCPmMoS+F2/Sb/LkNXwHXhELw3V5IXnMB8EFov1u+gml2WvX5OEqO4WNozAE/wJnjtP/sHVwT+z+ipEysXYBqovfkQKe8WV11pYCqIn9gP2fpVyoxTP527Sdtfloojet49uiREd0IlAQ46e1w27jmATCmb0vDNJyV2uMy3yw2WDwjoe32DeGHbMz47jzdQsnGpxCmtck/WvTFwEfTa4EpZmqGteGrDQf2GuagEPw1j9D+EHb53AEgr+ODBuKhL3Lg5Ceac7Wrw52lXtnwjTq2HMuORcuK2uPTyCpx7zRVk3/ol1IQJ2pWChyfdPuhznlNBJylv1iODm/e3MeDK+PAMEGOtbR+G9sBOoYEsqqqS9ELA8tWDzteqDOcLkNxzVlG1+mv/yi9fk7QgHnkLuasPI/m4bVaDVaHxEpjbyhcJYcNrT23gcuy0MxF5Yu1Kh2qKqt8PfgzOSyGgA=",
            "sgntr" => "MEUCIQCiVFn/gcxD5gPe1ZMxHtpanHgcne0P4WmMH1vpqse1WQIgaFeZKVIcUGZd28omQZQZQwvuY5Ln92cFTGlKH7xrJRY=",
      "channelType" => nil,
           "remark" => nil,
       "systemCode" => "G08",
           "reqSeq" => "31000201807110031096213544C63444",
          "charset" => "utf-8",
           "operNo" => nil,
         "reserve2" => nil,
          "version" => "02",
        "transDate" => "20180711",
        "transType" => "000000",
           "source" => nil,
     "securityType" => nil,
          "reqTime" => "20180711101437336",
        "transTime" => "101437336",
    "channelNumber" => nil,
          "reserve" => nil,
         "branchNo" => nil,
      "merchantNum" => "3300001000004834",
        "transCode" => "SCS_N000001"
}


body = Json CmbcUtils.decrypt(@t['body'])

{
            clientId: "000008",
             fundAcc: "9902000008069411",
              dcFlag: "2",
            tranDate: "20180711",
            tranTime: "101425227",
       draweeAccType: "",
       draweePartyId: "305100000013",
     draweePartyName: "中国民生银行",
         draweeAccNo: "6226220114234379",
       draweeAccName: "西门吹雪",
    currencyCategory: "",
          tranAmount: "1472.00",
        payeeAccType: "P",
        payeePartyId: "",
      payeePartyName: "",
          payeeAccNo: "9902000008069411",
        payeeAccName: "帝王洁具",
          postscript: "手机转账",
             summary: "手机转账"
}
