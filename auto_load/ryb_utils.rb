module Ns
  module RybUtils

    # JAR = Rjb::load(Dir['cmbc/ryb_jars/*.jar'].join(':'), ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

    # RYB_PUBLIC_CERT = MyEnv[:ryb_public_cert]
    # STR             = Rjb::import("java.lang.String")
    # MESSAGE_SENDER  = Rjb::import("com.cmbc.connect.impl.DBankHttpsMessageSender")
    # HASHMAP         = Rjb::import("java.util.HashMap")

    module_function

    # 借记卡信息查询
    def card_bin_qry tenant_merchant, doc
      common(tenant_merchant.platform_merchant, 'MELECardBinQuery', doc)
    end

    # 上传银行卡照片
    def card_img_upload tenant_merchant, doc
      common(tenant_merchant.platform_merchant, 'MECardImgUpload', doc)
    end

    # 身份证照片上传
    def id_photo_upload tenant_merchant, doc
      data = {
        IdNo: tenant_merchant.owner[:idcard_num],
        CifName: tenant_merchant.owner[:name],
        IdPASide: doc[:a_side],
        IdPBSide: doc[:b_side]
      }
      common(tenant_merchant.platform_merchant, 'MELEIdPhotoUpload', data)
    end

    # 预风评提交
    def risk_commit tenant_merchant, risk_result
      platform_merchant = tenant_merchant.platform_merchant
      fund_lab = FundLab.find(tenant_merchant.direct_before[:fund_lab_id])
      data = {
        ActionCode: platform_merchant.cmbc_direct[:merchantNo] + '1003',
        RiskResult: risk_result,
        ProdId: fund_lab.code,
        IdNo: tenant_merchant.owner[:idcard_num]
      }
      common(platform_merchant, 'MERiskForOpenCommit', data)
    end

    # 开户
    def account_open tenant_merchant, doc, channel_jnl_no
      bank_card = BankCard.find(tenant_merchant.direct_before[:bank_card_id])
      fund_lab = FundLab.find(tenant_merchant.direct_before[:fund_lab_id])
      data = {
        CifName: bank_card.owner_name,
        IdNo: tenant_merchant.owner[:idcard_num],
        MobilePhone: bank_card.contact_mobile,
        TAcNo: bank_card.account_num,
        PwdResult: doc[:pwd_result],
        PwdResultConfirm: doc[:pwd_result_confirm],
        RandJnlNo: doc[:rand_jnl_no],
        Random: doc[:random],
        IsSignFund: '0',
        ProdSubId: fund_lab.code,
        # 这里还有短信验证码的两个字段，不知道商户是否配置
        # MessageTaskId: '',
        # MessageCode: '',
        IsAgreeProtocol: tenant_merchant.direct_before[:is_agree_protocol],
        TerminalType: tenant_merchant.direct_before[:terminal_type],
        IdPNo: tenant_merchant.direct_before[:id_photo_upload_resp][:id_p_no],
        PerInfoAnswer: tenant_merchant.direct_before[:perinfo_que_result],
        DistrictCode: '460100',
        Street: '清龙路233号',
        Occupation: '47', # 82-不便分类的其他从业人员时，OccupationRemark才要上送
        # OccupationRemark: '软件开发工程师',
        Company: '深圳理财',
        CrsPersonState: tenant_merchant.direct_before[:crs_person_state]
      }
      common(tenant_merchant.platform_merchant, 'MEAccountOpen', data, channel_jnl_no)
    end

    # 开户结果查询
    def account_open_qry tenant_merchant
      data = {
        OriginateChannelSerialNo: tenant_merchant.direct_before[:channel_jnl_no]
      }
      common(tenant_merchant.platform_merchant, 'MEAccountOpenQuery', data)
    end

    # 电子账户资产信息查询
    def acc_assets_qry tenant_merchant
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no],
        ProductId: 'RYB'
      }
      common(tenant_merchant.platform_merchant, 'MEAccountAssetsQuery', data)
    end

    # 如意宝客户收益明细查询
    def his_income_qry tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no],
        ProdSubId: FundLab.find(tenant_merchant.direct_info[:fund_lab_id]).code
      }
      common(tenant_merchant.platform_merchant, 'MELERybHisIncomeQuery', data.merge(doc))
    end

    # 如意宝签约、解约
    def ryb_open_acc tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MELERybOpenAccount', data.merge(doc))
    end

    # 从绑定卡入金
    def buy tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MELEBankInnnerTransfer', data.merge(doc))
    end

    # 不确定交易查询
    def qry_tran tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEQryTransStatus', data.merge(doc))
    end

    # 快速赎回
    def redeem_t0 tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MELEBankRouterOutTransfer', data.merge(doc))
    end

    # 快速赎回
    def redeem_t1 tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MELERybReserveRedeemToC', data.merge(doc))
    end

    # 查询电子账户基本信息
    def basic_info tenant_merchant
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEAccountQuery', data)
    end

    # 电子账户交易明细查询
    def trans_qry tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEEAcnoTrsJnlQuery', data.merge(doc))
    end

    # 交易密码变更
    def pwd_change tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'METransPasswordChange', data.merge(doc))
    end

    # 交易密码重置申请
    def pwd_reset_req tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'METransPasswordResetRequest', data.merge(doc))
    end

    # 交易密码重置
    def pwd_reset tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'METransPasswordReset', data.merge(doc))
    end

    # 手机号变更(原手机号可以收到短信)
    def phone_change tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEPhoneChangeForOldPhoneMsg', data.merge(doc))
    end

    # 手机号变更(原手机号不能收到短信)
    def phone_reset tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEPhoneChangeWithoutOldPhoneMsg', data.merge(doc))
    end

    # 变更绑定卡
    def bind_card_change tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEBindCardChange', data.merge(doc))
    end

    # 非零资产变更绑定卡申请发起
    def bind_card_change_req tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEBindCardChangeApprovalRequest', data.merge(doc))
    end

    # 根据审核结果变更绑定卡
    def bind_card_change_by_approval tenant_merchant, doc
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'MEBindCardChangeByApproval', data.merge(doc))
    end

    # TemplateId
    # C01:开户场景获取短信验证码
    # C02:本行卡验证获取短信验证码
    # C03:动账类交易获取短信验证码
    # C04:电子账户销户场景
    # C05:电子账户解锁（核心六个月无交易）场景
    # P01:交易密码变更场景获取短信验证码
    # P02:交易密码解锁场景获取短信验证码
    # P03:交易密码重置申请场景获取短信验证码
    # P04:交易密码重置场景获取短信验证码
    # P05:手机号码修改（原手机号可以收到短信,验证原手机验证码）场景
    # P06:手机号码修改（原手机号不能收到短信）场景
    # P07:手机号码修改（原手机号可以收到短信,验证新手机验证码）场景
    # P08:零余额签约
    # P09:零余额解约
    # P10:变更绑定卡申请
    # P11:变更绑定卡
    # P12:动账通知服务解约
    # P13:扫码付签约
    # P14:小额免密签约
    # P15:优E贷申请授权获取短信验证码
    def get_phone_code tenant_merchant, doc
      common(tenant_merchant.platform_merchant, 'MELEGetPhoneCode', doc)
    end

    # 生成密码随机数
    def generate_rand tenant_merchant
      data = {
        RandType: '1' # 1-电子账户交易密码;2-查询密码;3-登录密码;4-混合密码
      }
      common(tenant_merchant.platform_merchant, 'MELEGenerateRand', data)
    end

    # 获取Token 入金出金交易中使用
    def token_generate tenant_merchant
      data = {
        EProtocolAcNo: tenant_merchant.direct_info[:e_protocol_ac_no]
      }
      common(tenant_merchant.platform_merchant, 'METokenGenerate', data)
    end

    # 最新行情查询
    def prod_info_qry platform_merchant
      common(platform_merchant, 'MELERybProdInfoQuery')
    end

    # 历史行情查询
    def prod_his_info_qry platform_merchant, doc
      common(platform_merchant, 'MELERybProdInfoQuery', doc)
    end

    # 风评题目查询
    def risk_que_qry platform_merchant
      data = {
        ActionCode: platform_merchant.cmbc_direct[:merchantNo] + '1003'
      }
      common(platform_merchant, 'MERiskQuestionQry', data)
    end

    # 个人信息问题查询
    def perinfo_que_qry platform_merchant
      data = {
        RiskType: '01'
      }
      common(platform_merchant, 'MEQryCustRiskPerInfoQuestion', data)
    end

    # 查询行列表和省列表
    def qry_pathinfo platform_merchant
      common(platform_merchant, 'MEInitLargePathInfo')
    end

    # 根据省编号查询市列表
    def qry_citylist platform_merchant, doc
      common(platform_merchant, 'MEQryCityListByProvinceCode', doc)
    end

    # 根据市编号和行编号查询分行列表
    def qry_deptlist platform_merchant, doc
      common(platform_merchant, 'MEQryDeptListByCityAndBank', doc)
    end

    # 通用方法
    def common platform_merchant, code, data = {}, channel_jnl_no = nil
      # # 取到需要用到的变量
      # pri_path = platform_merchant.ryb_pri_path
      # pin = platform_merchant.cmbc_direct[:merchantPemPfxPin]
      # url = platform_merchant.cmbc_direct[:webgateway_url]
      # merchant_no = platform_merchant.cmbc_direct[:merchantNo]
      # client_jks = platform_merchant.ryb_client_jks
      # trust_jks = platform_merchant.ryb_trust_jks
      # client_jks_pwd = platform_merchant.cmbc_direct[:clientJksPwd]
      # # 为变量做java转换
      # message_sender = MESSAGE_SENDER.new(pri_path, pin, RYB_PUBLIC_CERT, url, merchant_no, client_jks, trust_jks, client_jks_pwd, client_jks_pwd)
      # code = STR.new_with_sig('Ljava.lang.String;', code)
      # if channel_jnl_no.nil?
      #   channel_jnl_no = '621692' + Time.now.strftime('%Y%m%d') + Time.now.to_datetime.strftime('%H%M%S%L') + merchant_no.to_s + '0000'
      # end
      # channel_jnl_no = STR.new_with_sig('Ljava.lang.String;', channel_jnl_no)
      # hashmap = HASHMAP.new
      # # data填充至hashmap
      # unless data.empty?
      #   data.each_pair{ |k, v| hashmap.put(STR.new_with_sig('Ljava.lang.String;', k.to_s), STR.new_with_sig('Ljava.lang.String;', v.to_s)) }
      # end
      # # 发起请求
      # result = message_sender.sendMessage(code, hashmap, channel_jnl_no).toString
      # result[1...-1].split(', ').map{ |a| a.split('=') }.to_h.symbolize_keys

      pin = platform_merchant.cmbc_direct[:merchantPemPfxPin]
      url = platform_merchant.cmbc_direct[:webgateway_url]
      merchant_no = platform_merchant.cmbc_direct[:merchantNo]
      client_jks_pwd = platform_merchant.cmbc_direct[:clientJksPwd]
      
      if channel_jnl_no.nil?
        channel_jnl_no = '621692' + Time.now.strftime('%Y%m%d') + Time.now.to_datetime.strftime('%H%M%S%L') + merchant_no.to_s + '0000'
      end
      doc = {
        env: MyEnv.config[:stage],
        merchant_id: platform_merchant._id,
        channel_jnl_no: channel_jnl_no,
        url: url,
        pem_pfx_pin: pin,
        merchant_no: merchant_no,
        client_jks_pwd: client_jks_pwd,
        code: code,
        data_map: data
      }
      # 发起请求
      result = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ryb/send', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      result[1...-1].split(', ').map{ |a| a.split('=') }.to_h.symbolize_keys
    end

  end
end
