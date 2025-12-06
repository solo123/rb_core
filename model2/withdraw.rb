# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com


# {
#     "mch_withdraw_id": #商户发起提现的单号，需保证每一个merchant_id唯一
#     "withdraw_type": # 1. 为提现到绑定银行卡，
#     "bank_card_id": 提现的银行卡ID，
#     "local_flag": #提现所采取的汇路，参考民生的数字 0:本地；1：异地；2:小额;3大额;4:上海同城; 5:网银互联; 6:北京同城
#     "amount":  #提现金额
#     "trade_fee" #提现手续费
#     "voucher": 提现凭证
#     "remarks" #备注
#     "op_user_id":""#操作员编号
# }
module Ns
  CMBC_AUTH_URL_TMPL = '%s/eweb/b2e/connect.do'
  class Withdraw
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    include OrderNotifyable

    # as_json_filter without:, with:
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }

    field :mch_withdraw_id, type: String
    field :withdraw_type, type: Integer, default: 1
    # field :bank_card_id, type: Integer
    field :local_flag, type: Integer #多种汇路，由前端传入，可以是 0, 1, 2, 3, 4, 5, 6

    field :amount, type: Integer, default: 0 #cent
    field :trade_fee, type: Integer, default: 0

    field :status, type: Integer, default: -1 #"status":  # 提现业务状态，1. 提现处理中，2. 提现成功，3. 提现失败, -1初始未提交

    field :trnId, type: String, default: ->{ uniq_inc_str } #用于cmbc的唯一标识
    field :insId, type: String, default: ->{ uniq_inc_str }

    belongs_to :bank_card, inverse_of: nil
    belongs_to :merchant, inverse_of: nil
    belongs_to :withdraw_route, inverse_of: nil
    index({merchant_id: 1, mch_withdraw_id: 1}, unique: true)

    as_json_filter methods: %i[merchant_info bank_card_info]

    before_create do |s|
      s[:level_code] = s.merchant.level_code
      # 20200305 add 中投提现可以支持分账结算，如果传了settle_list，则需提前验证支付路由是否完整
      if self[:settle_list].present?
        app_raise :settle_list_err if self[:withdraw_type] != 3
        mids = self[:settle_list].map{ |sl| sl[:merchant_id] }
        app_raise :settle_list_err if wrs = WithdrawRoute.enabled.where(:merchant_id.in => mids, withdraw_type: 3).distinct(:sub_mch_id).count != mids.count
      end
    end

    after_update do |s|
      if status_changed? && status == 2 # 成功了就触发
        # 冗余 trade_order
        TradeOrder.withdraw_add(s)
        # 发送成功通知
        s.withdraw_notified
      elsif status_changed? && status == 3
        # 失败需要发送邮件通知
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn,zyq@pooul.cn,liuruiping@pooul.cn,zenghui@pooul.cn,zhangsimin@pooul.cn,tangxiangyong@pooul.cn',
          :subject => "严重：环境: #{ (MyEnv.config[:stage] == 'production' ? '生产' : '测试') }，提现失败记录",
          :body    => "提现失败，id为#{ s.id }, 报错: #{ s[:status_info] }\n" +
                      "平台商户名称/平台商户编号: #{ s.platform_merchant_id + '/' + s.platform_merchant_info[:platform_business_short_name] }\n" +
                      "商户名称/商户编号: #{ s.merchant_id + '/' + s.merchant_info[:business_short_name] }\n" +
                      "失败金额: #{ s.amount.to_yuan }"
        )
        # 20210423 add 如果是自动提现的就要记录起来失败的id
        if self[:voucher] == 'auto_withdraw_to_bank_card'
          Debug.log(title: 'auto_withdraw_failed', withdraw_id: self.id)
        end
      end
    end

    def merchant_info
      merchant&.basic_info
    end

    def platform_merchant_info
      platform_merchant_id.present? ? Merchant.find(platform_merchant_id)&.basic_info.rename_keys(TradeOrder::PlatformMerchantKeys) : {}
    end

    def parent_merchant_info
      merchant.parent&.basic_info.rename_keys(TradeOrder::ParentMerchantKeys)
    end

    def bank_card_info
      self[:bank_card_id].present? ? bank_card&.basic_info : nil
    end

    # def yz_route
    #   # withdraw_type: 2 就是云卓
    #   q = { withdraw_type: 2, merchant_id: merchant_id }
    #   wr = WithdrawRoute.enabled.where(q).sample
    #   if wr.nil? && merchant === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
    #     q[:merchant_id] = merchant[:platform_merchant_id]
    #     wr = WithdrawRoute.enabled.where(q).sample
    #   end
    #   wr
    # end

    # 查询
    def query
      return unless status == 1 # 等于提现中才需要去查询，否则直接返回就行

      case self.withdraw_type
      when 1
        commit_query_to_cmbc
      when 2
        commit_query_to_yz
      when 3
        commit_query_to_ztfz
      when 15
        commit_query_to_ztdf
      when 22
        commit_query_to_ztfzdf
      when 40
        commit_query_to_snb
      else
      end
    end

    # 提现
    def commit
      # 校验这个提现路由是否是这个商户的
      if self[:withdraw_route_id]
        # 易票联的时候要注意trans_out字段
        app_raise :withdraw_route_err if withdraw_type == 2 && withdraw_route.merchant_id != merchant_id && withdraw_route.merchant_id != self[:trans_out]
        app_raise :withdraw_route_err if withdraw_type.in?([3, 15, 22, 40]) && withdraw_route.merchant_id != merchant_id && withdraw_route.merchant_id != self[:platform_merchant_id]
      end

      case self.withdraw_type
      when 1
        commit_withdraw_to_cmbc
      when 2
        commit_withdraw_to_yz
      when 3
        commit_withdraw_to_ztfz
      when 15
        commit_withdraw_to_ztdf
      when 22
        commit_withdraw_to_ztfzdf
      when 40
        commit_withdraw_to_snb
      else
      end
    end

    # 民生查询
    def commit_query_to_cmbc
      # send query to cmbc
      yq = merchant.get_yq_config
      app_raise :yq_config_absence unless yq.present?

      xml_str = Nokogiri::XML::Builder.new(:encoding => 'GB2312') do |xml|
        xml.CMBC(:header => '100', :version => '100', :security => 'none', :lang => 'chs', :trnCode => 'qryXfer') {
          xml.requestHeader {
            xml.dtClient Time.now.strftime('%F %T')
            xml.clientId yq[:client_id]
            xml.userId yq[:user_id]
            xml.userPswd yq[:user_password]
            xml.language 'chs'
            xml.appId 'nsbdes'
            xml.appVer '201'
          }
          xml.xDataBody {
            xml.trnId trnId # 每次交易我们传给银企直连的 trnId
            xml.cltcookie
            xml.insId insId # 每次交易我们传给银企直连的 insId
          }
        }
      end.to_xml

      url = CMBC_AUTH_URL_TMPL % yq[:auth_url]
      res = HTTParty.post url, body: xml_str
      r = Hash.from_xml res.body.sub('GB2312', 'GBK')#.encode(Encoding::UTF_8, Encoding::GB2312)

      cmbc_status_doc = r.dig('CMBC', 'responseHeader', 'status')
      cmbc_statusId_doc = r.dig('CMBC', 'xDataBody', 'statusId')
      app_raise(:cmbc_resp_err) if cmbc_statusId_doc.nil?
      status_info = cmbc_statusId_doc.values.join(',')

      st = case
           when cmbc_status_doc['code'] == 'WYHL01' then 1
           when cmbc_status_doc['code'] != '0' then 3
           when cmbc_statusId_doc['statusCode'].in?(['3', '4']) then 1
           when cmbc_statusId_doc['statusCode'] == '0' then 2
           # when cmbc_statusId_doc['statusCode'] == '2' then 3
           else 3
           end

      update status: st, debug: r, status_info: status_info

      if st == 3
        withdraw_fail
      end
    end

    # 民生提现
    def commit_withdraw_to_cmbc
      yq = merchant.get_yq_config
      app_raise :yq_config_absence unless yq.present?

      bk = bank_card

      _bankCode = case local_flag
                 when 5 then bk[:cyber_bank_code]
                 when 2, 3, 4, 6 then bk[:bank_sub_code]
                 end

      xml_str = Nokogiri::XML::Builder.new(:encoding => 'GB2312') do |xml|
        xml.CMBC(:header => '100', :version => '100', :security => 'none', :lang => 'chs', :trnCode => 'Xfer') {
          xml.requestHeader {
            xml.dtClient Time.now.strftime('%F %T')
            xml.clientId yq[:client_id]
            xml.userId yq[:user_id]
            xml.userPswd yq[:user_password]
            xml.language 'chs'
            xml.appId 'nsbdes'
            xml.appVer '201'
          }
          xml.xDataBody {
            xml.trnId trnId
            xml.cltcookie
            xml.insId insId
            xml.acntNo yq[:acnt_no]   # 这个一定是平台商户yq_config里面的银行账号
            xml.acntName yq[:acnt_name]   # 这个一定是平台商户yq_config里面的银行户名
            xml.acntToNo bk[:account_num] # 通过传入的bank_id找到里面的银行账号。字段是 account_num
            xml.acntToName bk[:owner_name] # 通过传入的bank_id找到里面的银行账号。字段是 owner_name
            xml.externBank (bk.cmbc_bank? ? '0' : '1') # 通过传入的bank_id找到是否是民生银行 字段是 cmbc_bank
            xml.localFlag self[:local_flag]   # 多种汇路，由前端传入，可以是 0, 1, 2, 3, 4, 5, 6
            xml.rcvCustType bk[:account_type] # 收款人账户类型，1: 对公, 2: 对私。通过bank_id找到account_type字段
            xml.bankCode _bankCode # 根据bank_id查找具体的行号，汇路为5时，用cyber_bank_code字段；汇路0, 1时，不需要传；2，3，4，6传bank_sub_code
            xml.bankName bk[:bank_full_name] # 银行全名， 根据bank_id可查到 bank_full_name 字段
            xml.bankAddr '' # 不需要填写，传空字符串
            xml.areaCode # 不需要填写，也不需要传空字符串
            xml.amount amount.to_d / 100 # 金额，前端传入
            xml.explain self[:remarks] || '提现' # 转账附带信息，前端传入，使用remarks字段
          }
        }
      end.to_xml

      url = CMBC_AUTH_URL_TMPL % yq[:auth_url]
      res = HTTParty.post url, body: xml_str
      r = Hash.from_xml res.body.sub('GB2312', 'GBK')#.encode(Encoding::UTF_8, Encoding::GB2312)
      cmbc_status_doc = r.dig('CMBC', 'responseHeader', 'status')
      app_raise(:cmbc_resp_err) if cmbc_status_doc.nil?

      doc = {
        status:      cmbc_status_doc['code'].in?(['0', 'WYHL01']) ? 1 : 3,
        debug:  r,
        status_info: cmbc_status_doc.values.join(',')
      }
      update doc

      doc[:status] == 1 && commit_withdraw_succ
    end

    # 云卓查询
    def commit_query_to_yz
      route = withdraw_route
      url = 'https://efps.epaylinks.cn/api/txs/pay/withdrawalToCardQuery'
      data = {
        customerCode: route[:sub_mch_id],
        outTradeNo: id,
        nonceStr: nonce_str
      }
      headers = {
        'x-efps-sign-no' => route[:channel_key_no], # 签名证书的序列号
        'x-efps-sign-type' => 'SHA256withRSA',
        'x-efps-sign' => route.sign(data.to_json), # 签名值
        'x-efps-timestamp' => Time.current.strftime('%Y%m%d%H%M%S')
      }
      response = HTTParty.post(url, body: data.to_json, headers: { 'content-type' => 'application/json' }.merge(headers))
      doc = Json(response.body)
      if route.verify(response.body, response.headers['x-efps-sign'])
        status_info = [doc[:payState], doc[:returnMsg]].join(',')
        st = case doc[:payState]
             when '00' then 2
             when '01' then 3
             when '02' then 3
             when '03' then 1
             else 3
             end
      else
        app_raise :verify_err
      end
      update status: st, status_info: status_info, debug: response
      if st == 3
        withdraw_fail
      end
    end

    # 云卓代付
    def commit_withdraw_to_yz
      route = withdraw_route
      app_raise :no_route unless route.present?

      bk = bank_card

      url = 'https://efps.epaylinks.cn/api/txs/pay/withdrawalToCard'
      data = {
        outTradeNo: id,
        customerCode: route[:sub_mch_id],
        amount: amount.to_s,
        bankUserName: route.encrypt(bk[:owner_name]),
        bankCardNo: route.encrypt(bk[:account_num]),
        bankName: bk[:bank_full_name],
        bankAccountType: (bk[:account_type] == 1 ? '1' : '2'), # 1：对公，2：对私
        payCurrency: 'CNY',
        # notifyUrl: 'https://md.pooul.com/v2_test/notify',
        nonceStr: nonce_str
      }
      if bk[:account_type] == 1
        data.merge!({ bankNo: bk[:bank_sub_code] }) # 银行联行号，对公必须传
      end
      headers = {
        'x-efps-sign-no' => route[:channel_key_no], # 签名证书的序列号
        'x-efps-sign-type' => 'SHA256withRSA',
        'x-efps-sign' => route.sign(data.to_json), # 签名值
        'x-efps-timestamp' => Time.current.strftime('%Y%m%d%H%M%S')
      }
      response = HTTParty.post(url, body: data.to_json, headers: { 'content-type' => 'application/json' }.merge(headers))
      doc = Json(response.body)
      if route.verify(response.body, response.headers['x-efps-sign'])
        status_info = [doc[:payResult], doc[:returnMsg]].join(',')
        d = {
          status:     doc[:payResult].in?(['00', '03']) ? 1 : 3,
          status_info: status_info,
          debug:   response
        }
        update d
        d[:status] == 1 && commit_withdraw_succ
      else
        update({ status: 3, debug: response })
      end
    end

    # 中投分账查询
    def commit_query_to_ztfz
      route = withdraw_route
      url = 'https://www.umbpay.cn/cashier/trans/service.do'
      platmerid = PayRoute::Ztfz::PLATMERID
      merchant = route.merchant
      mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
      platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
      head = {
        platmerid: platmerid,
        tranflow: platmerid + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CAS008',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        oritrancode: 'CAS010',
        oritranflow: self_withdraw_id,
      }
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: route.sign(d) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: route.encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body)
      r = Json(resp)
      if route.verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
        status_info = [r[:message][:data][:body][:orirespcode], r[:message][:data][:body][:orirespmsg]].join(',')
        st = case r[:message][:data][:body][:oritranstatus]
             when '01' then 2
             when '02' then 1
             when '03' then 3
             else 3
             end
      else
        app_raise :verify_err
      end

      update status: st, status_info: status_info, debug: r
      if st == 3
        withdraw_fail
      end
    end

    # 中投分账提现
    def commit_withdraw_to_ztfz
      route = withdraw_route
      app_raise :no_route unless route.present?

      # bk = bank_card

      url = 'https://www.umbpay.cn/cashier/trans/service.do'
      platmerid = PayRoute::Ztfz::PLATMERID
      merchant = route.merchant
      mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
      platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
      self_withdraw_id = platmerid + SecureRandom.hex(8)
      self.update(self_withdraw_id: self_withdraw_id)
      head = {
        platmerid: platmerid,
        tranflow: self_withdraw_id,
        trancode: 'CAS010',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: route.sub_mch_id,
      }
      profitamtlist = trade_fee > 0 ? [{ merid: platmerid, profitamt: trade_fee.to_yuan }] : []
      # 20200305 add 中投提现支持分账结算
      sur_amount = amount # 发起提现商户剩余金额
      if self[:settle_list].present?
        mids = self[:settle_list].map{ |sl| sl[:merchant_id] }
        wrs = WithdrawRoute.enabled.where(:merchant_id.in => mids, withdraw_type: 3).all
        self[:settle_list].each do |sl|
          wr = wrs.select{ |w| w[:merchant_id] == sl[:merchant_id] }.first
          profitamtlist << { merid: wr[:sub_mch_id], profitamt: sl[:amount].to_yuan }
          sur_amount -= sl[:amount]
        end
      end
      body.merge!({ profitamtlist: { profitamtList: profitamtlist }.to_json }) if profitamtlist.length > 0
      body.merge!({ amount: sur_amount.to_yuan, tranamt: (amount + trade_fee).to_yuan })
      body.merge!({ remark: (self[:remarks].present? ? self[:remarks] : (merchant.dig(:business, :short_name).to_s + '虚拟账户提现')) })
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: route.sign(d) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: route.encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body)
      r = Json(resp)
      if route.verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
        status_info = [r[:message][:data][:head][:respcode], r[:message][:data][:head][:respmsg]].join(',')
        d = {
          status:       r[:message][:data][:head][:respcode].in?(['C000000000', 'W000000000']) ? 1 : 3,
          status_info:  status_info,
          debug:   resp
        }
        update d
        d[:status] == 1 && commit_withdraw_succ
      else
        update({ status: 3, debug: r })
      end
    end

    # 中投代付查询
    def commit_query_to_ztdf
      route = withdraw_route
      url = 'https://www.umbpay.cn:9380/agentCollPayPlatPre/msgProcess/acceptXmlReq.do'
      head = {
        version: '2.0.0',
        msgtype: '0001',
        channelno: '99',
        merchantno: route[:sub_mch_id],
        trandate: Time.current.strftime('%Y%m%d'),
        trantime: Time.current.strftime('%H%M%S'),
        bussflowno: route[:sub_mch_id] + SecureRandom.hex(8),
        trancode: 'CP0004',
      }
      body = {
        orgTranFlow: self_withdraw_id,
      }
      d = { data: { body: body, head: head } }
      data = { message: { data: { body: body, head: head }, sign: route.sign(d) } }
      doc = {
        mac: '',
        xml: route.encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body.to_s[4..-1])
      r = Hash.from_simple_xml(resp)
      if route.verify({ data: r[:message][:data] }, r[:message][:sign])
        status_info = r[:message][:data][:body][:tranState]
        st = case r[:message][:data][:body][:tranState]
             when '00' then 1
             when '01' then 2
             when '02' then 1
             when '03' then 3
             else 3
             end
      else
        app_raise :verify_err
      end

      update status: st, status_info: status_info, debug: r
      if st == 3
        withdraw_fail
      end
    end

    # 中投代付提现
    def commit_withdraw_to_ztdf
      route = withdraw_route
      app_raise :no_route unless route.present?

      bk = bank_card

      url = 'https://www.umbpay.cn:9380/agentCollPayPlatPre/msgProcess/acceptXmlReq.do'
      self_withdraw_id = route[:sub_mch_id] + SecureRandom.hex(8)
      self.update(self_withdraw_id: self_withdraw_id)
      head = {
        version: '2.0.0',
        msgtype: '0001',
        channelno: '99',
        merchantno: route[:sub_mch_id],
        trandate: Time.current.strftime('%Y%m%d'),
        trantime: Time.current.strftime('%H%M%S'),
        bussflowno: self_withdraw_id,
        trancode: 'CP0003',
      }
      body = {
        merPlatAcctAlias: self[:acct_alias], # 商户平台付款账户别名
        protocolNo: self[:protocol_no], # 协议号
        bankName: bk[:bank_name],  # 付款银行名称
        accountNo: bk[:account_num], # 账号
        accountName: bk[:owner_name], # 账户名称
        accountType: bk[:account_type] == 0 ? '00' : '01', # 账号类型 00 对私 01 对公
        openProvince: bk[:province].sub('省', '').sub('自治区', ''), # 开户行所在省
        openCity: bk[:urbn].sub('市', ''), # 开户行所在市
        openName: bk[:bank_name], # 开户行名称
        tranAmt: amount.to_yuan, # 交易金额
        curType: 'CNY', # 币种
        bsnType: self[:business_type].present? ? self[:business_type] : '09100', # 业务类型
        certType: '01', # 开户证件类型
        certNo: bk[:idcard_num], # 证件号
        mobileNo: bk[:contact_mobile], # 手机号码
        prodInfo: self[:remarks], # 商品信息
        msgExt: self[:remarks], # 附加信息
      }.compact_blank
      d = { data: { body: body, head: head } }
      data = { message: { data: { body: body, head: head }, sign: route.sign(d) } }
      puts data.to_json
      doc = {
        mac: '',
        xml: route.encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body.to_s[4..-1])
      r = Hash.from_simple_xml(resp)
      if route.verify({ data: r[:message][:data] }, r[:message][:sign])
        status_info = [r[:message][:data][:head][:respcode], r[:message][:data][:head][:respmsg]].join(',')
        d = {
          status:       r[:message][:data][:head][:respcode] == 'C000000000' ? 1 : 3,
          status_info:  status_info,
          debug:   r
        }
        update d
        d[:status] == 1 && commit_withdraw_succ
      else
        update({ status: 3, debug: r })
      end
    end

    # 中投分账代付查询
    def commit_query_to_ztfzdf
      route = withdraw_route
      url = 'https://www.umbpay.cn/cashier/trans/service.do'
      platmerid = PayRoute::Ztfz::PLATMERID
      merchant = route.merchant
      mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
      platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
      head = {
        platmerid: platmerid,
        tranflow: platmerid + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CAS022',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        oritranflow: self_withdraw_id,
      }
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: route.sign(d) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: route.encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body)
      r = Json(resp)
      if route.verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
        status_info = [r[:message][:data][:body][:orirespcode], r[:message][:data][:body][:orirespmsg]].join(',')
        st = case r[:message][:data][:body][:oristate]
             when '00' then 2
             when '04' then 1
             when '01' then 3
             else 1
             end
      else
        app_raise :verify_err
      end

      update status: st, status_info: status_info, debug: r
      if st == 3
        withdraw_fail
      end
    end

    # 中投分账代付提现
    def commit_withdraw_to_ztfzdf
      route = withdraw_route
      app_raise :no_route unless route.present?

      bk = bank_card

      url = 'https://www.umbpay.cn/cashier/trans/service.do'
      platmerid = PayRoute::Ztfz::PLATMERID
      merchant = route.merchant
      mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
      platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
      self_withdraw_id = platmerid + SecureRandom.hex(8)
      self.update(self_withdraw_id: self_withdraw_id)
      head = {
        platmerid: platmerid,
        tranflow: self_withdraw_id,
        trancode: 'CAS021',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      feeamt = bk[:account_type] == 0 ? 80 : 20
      profitamt = trade_fee
      app_raise :route_trade_rate_err if profitamt < 0
      body = {
        merid: route.sub_mch_id,
        bankcode: bk[:zt_bank_code],
        accounttype: bk[:account_type] == 0 ? '00' : '01',
        accountno: bk[:account_num],
        accountname: bk[:owner_name],
        tranamt: (amount + profitamt).to_yuan,
        payamt: amount.to_yuan,
        feeamt: feeamt.to_yuan,
      }
      profitamtlist = profitamt > 0 ? [{ merid: platmerid, profitamt: profitamt.to_yuan }] : []
      body.merge!({ profitamtlist: { profitamtList: profitamtlist }.to_json }) if profitamtlist.length > 0
      body.merge!({ remark: (self[:remarks].present? ? self[:remarks] : (merchant.dig(:business, :short_name).to_s + '虚拟账户代付')) })
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: route.sign(d) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: route.encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body)
      r = Json(resp)
      if route.verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
        status_info = [r[:message][:data][:head][:respcode], r[:message][:data][:head][:respmsg]].join(',')
        d = {
          status:       r[:message][:data][:head][:respcode].in?(['C000000000', 'W000000000']) ? 1 : 3,
          status_info:  status_info,
          debug:   resp
        }
        update d
        d[:status] == 1 && commit_withdraw_succ
      else
        update({ status: 3, debug: r })
      end
    end

    # 苏宁提现查询
    def commit_query_to_snb
      pm = merchant.platform_merchant
      transCode = 'snb.steward.pay.status.query'
      payload = {
        merchantId: pm[:snb_config][:merchant_no], # 商户编号
        platformcd: pm[:snb_config][:platform_no], # 平台编号
        orgChannelSerialNo: self[:self_withdraw_id], # 原交易流水号
      }.compact_blank
      result = SnbUtils.req(transCode, payload, pm)
      if result[:ret]
        status_info = '00000000,查询成功'
        st = case result[:payload][:orgTransStatus]
             when '00' then 2
             when '01' then 3
             when '02' then 1
             else 1
             end
        update status: st, status_info: status_info, debug: result
      else
        Debug.log(title: 'snb_withdraw_query_err', withdraw_id: id, result: result)
        app_raise :snb_withdraw_query_err
      end
    end

    # 苏宁提现
    def commit_withdraw_to_snb
      route = withdraw_route
      app_raise :no_route unless route.present?

      bk = BankCard.find(merchant.dig(:snb_info, :bank_card_id))

      pm = merchant.platform_merchant
      now = Time.current
      self_withdraw_id = pm[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5)
      self.update(self_withdraw_id: self_withdraw_id)
      transCode = 'snb.steward.account.withdraw'
      payload = {
        merchantId: pm[:snb_config][:merchant_no], # 商户编号
        platformcd: pm[:snb_config][:platform_no], # 平台编号
        merUserId: merchant.dig(:snb_info, :merUserId), # 会员号
        acctNbr: merchant.dig(:snb_info, :acctNbr), # 账号
        rcvAcctNbr: bk[:account_num], # 收款账户
        rcvAcctName: bk[:owner_name], # 收款账户名称
        rcvBankName: bk[:bank_name], # 收款账户开户行名
        rcvBankNo: bk[:snb_bank_code], # 收款账户银行行号
        transAmt: amount.to_yuan, # 交易金额
        # feeAmt: '', # 手续费，不必输
        # feeType: '', # 手续费手续费方式，不必输，1 内扣 2 外扣
        memo: self[:remarks], # 摘要
      }.compact_blank
      result = SnbUtils.req(transCode, payload, pm, self_withdraw_id)
      if result[:ret]
        d = {
          status:      1,
          status_info: '00000000,请求成功',
          debug:       result,
        }
        update d
        d[:status] == 1 && commit_withdraw_succ
      else
        update({ status: 3, debug: result })
      end
    end

    # 提现成功
    def commit_withdraw_succ
      w = self
      m = merchant
      if self[:settle_list].present?
        # 有分账的情况
        # 手续费
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     10,
          amount:       -w.trade_fee,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
        sur_amount = w.amount
        self[:settle_list].each do |sl|
          # 每个商户分的
          doc = {
            platform_merchant_id: w[:platform_merchant_id],
            payer_merchant_id: w[:merchant_id],
            payee_merchant_id: sl[:merchant_id],
            payer_merchant_info: Merchant.find(w[:merchant_id]).basic_info,
            payee_merchant_info: Merchant.find(sl[:merchant_id]).basic_info,
            amount: sl[:amount],
            transfer_type: 'withdraw_settle_auto_trans',
            voucher: w.id,
            remarks: 'withdraw_settle_auto_trans',
            op_user_id: 1
          }
          tr = InternalTransfer.create!(doc)
          #转出金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       -tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payer_merchant_id],
            account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          )
          # 转入金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payee_merchant_id],
            account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          )
          tr.update status: true
          sur_amount -= sl[:amount]
        end
        # 发起提现商户的金额
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     9,
          amount:       -sur_amount,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
      else
        # 提现金额
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     9,
          amount:       -w.amount,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
        # 手续费
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     10,
          amount:       -w.trade_fee,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
      end
    end

    # 提现失败
    def withdraw_fail
      w = self
      m = merchant
      if self[:settle_list].present?
        # 有分账的情况
        # 手续费
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     10,
          amount:       w.trade_fee,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
        sur_amount = w.amount
        self[:settle_list].each do |sl|
          # 每个商户分的
          doc = {
            platform_merchant_id: w[:platform_merchant_id],
            payer_merchant_id: sl[:merchant_id],
            payee_merchant_id: w[:merchant_id],
            payer_merchant_info: Merchant.find(sl[:merchant_id]).basic_info,
            payee_merchant_info: Merchant.find(w[:merchant_id]).basic_info,
            amount: sl[:amount],
            transfer_type: 'withdraw_settle_auto_trans_back',
            voucher: w.id,
            remarks: 'withdraw_settle_auto_trans_back',
            op_user_id: 1
          }
          tr = InternalTransfer.create!(doc)
          #转出金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       -tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payer_merchant_id],
            account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          )
          # 转入金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payee_merchant_id],
            account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          )
          tr.update status: true
          sur_amount -= sl[:amount]
        end
        # 发起提现商户的金额
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     9,
          amount:       sur_amount,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
      else
        # 提现金额
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     9,
          amount:       w.amount,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
        # 手续费
        BalanceAccount.log(
          biz_id:       w.id,
          biz_type:     10,
          amount:       w.trade_fee,
          trade_at:     w.created_at,
          merchant_id:  m.id,
          account_type: (w.withdraw_type == 22 ? 3 : w.withdraw_type),
          trans_out:    w[:trans_out]
        )
      end
    end
  end
end
