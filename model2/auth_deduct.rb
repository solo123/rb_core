#frozen_string_literal: true

module Ns
  class AuthDeduct

    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :mch_deduct_id, type: String # 商户测的收款记录id
    field :amount, type: Integer, default: 0 # cent
    field :deduct_type, type: Integer, default: 1 # 收款类型，主要用来区别 balance_account
    field :op_user_id, type: Integer # 授权收款操作员
    field :remarks, type: String # 授权收款说明
    field :status, type: Integer, default: -1 # 业务状态，-1. 初始未提交, 1. 处理中, 2. 成功, 3. 失败
    field :merchant_id, type: String # 收款商户编号
    field :platform_merchant_id, type: String # 收款商户对应平台商户编号
    field :target_merchant_id, type: String # 授权对应商户编号
    field :target_bank_id, type: String # 授权对应银行卡ID

    field :trnId, type: String, default: ->{ uniq_inc_str } # 用于cmbc的唯一标识
    field :insId, type: String, default: ->{ uniq_inc_str } # 用于cmbc的唯一标识

    belongs_to :merchant, inverse_of: nil
    belongs_to :target_merchant, class_name: 'Ns::Merchant', foreign_key: :target_merchant_id

    before_create do |s|
      s[:level_code] = s.merchant.level_code
      s[:target_level_code] = s.target_merchant.level_code
    end

    after_update do |s|
      if status_changed? && status == 2 # 成功了就触发
        # 冗余 trade_order
        TradeOrder.auth_deduct_add(s)
      end
    end

    def merchant_info
      merchant.basic_info
    end

    def platform_merchant_info
      platform_merchant_id.present? ? Merchant.find(platform_merchant_id).basic_info.rename_keys(TradeOrder::PlatformMerchantKeys) : {}
    end

    def parent_merchant_info
      merchant.parent.basic_info.rename_keys(TradeOrder::ParentMerchantKeys)
    end

    def target_merchant_info
      target_merchant.basic_info
    end

    def target_platform_merchant_info
      # 授权收款目标商户一般是普通或者平台商户，所以返回空
      {}
    end

    def target_parent_merchant_info
      target_merchant.parent.basic_info.rename_keys(TradeOrder::ParentMerchantKeys)
    end

    QUERY_YQ_BALANCE_XML = <<~EOH
      <?xml version="1.0" encoding="GB2312"?>
      <CMBC header="100" version="100" security="none" lang="chs" trnCode="qryBalNew">
        <requestHeader>
          <dtClient>%{curr_ts}</dtClient>
          <clientId>%{client_id}</clientId>
          <userId>%{user_id}</userId>
          <userPswd>%{user_password}</userPswd>
          <language>chs</language>
          <appId>nsbdes</appId>
          <appVer>201</appVer>
        </requestHeader>
        <xDataBody>
          <trnId>%{curr_ts2}</trnId>
          <cltcookie/>
          <acntList>
            <acntNo>%{acnt_no}</acntNo>
          </acntList>
        </xDataBody>
      </CMBC>
    EOH
    # 智能账簿查询余额
    def self.query_balance m
      yq_config = m.platform_merchant[:yq_config]
      bc = m.bank_cards.desc(:priority).first

      data = {
        curr_ts: Time.current.strftime('%F %T'),
        curr_ts2: Time.current.strftime('%Y%m%d%H%M%S'),
        acnt_no: bc.account_num
      } + yq_config.symbolize_keys.slice(:client_id, :user_id, :user_password)
      xml = format(QUERY_YQ_BALANCE_XML, data)
      url = CMBC_AUTH_URL_TMPL % yq_config[:auth_url]
      response = HTTParty.post url, body: xml

      Hash.from_xml(response.body.sub('GB2312', 'GBK'))
    end


    XML_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312"?>
      <CMBC header="100" version="100" security="none" lang="chs" trnCode="EnXfer">
        <requestHeader>
          <dtClient>%{curr_ts}</dtClient>
          <clientId>%{client_id}</clientId>
          <userId>%{user_id}</userId>
          <userPswd>%{user_password}</userPswd>
          <language>chs</language>
          <appId>nsbdes</appId>
          <appVer>201</appVer>
        </requestHeader>
        <xDataBody>
          <trnId>%{trnId}</trnId>
          <cltcookie/>
          <insId>%{insId}</insId>
          <acntNo>%{acnt_no}</acntNo>
          <acntToNo>%{acnt_to_no}</acntToNo>
          <amount>%{amount}</amount>
          <payType>0</payType>
          <explain>%{remarks}</explain>
          <actDate>%{date}</actDate>
        </xDataBody>
      </CMBC>
    EOH
    # 授权收款接口
    def commit_deduct_to_cmbc
      yq_config = merchant.get_yq_config
      # bc = merchant.bank_cards.desc(:priority).first
      bc = BankCard.find_by(id: target_bank_id)
      data = {
        curr_ts: Time.now.to_i,
        acnt_no: bc.account_num, # 付钱账号
        acnt_to_no: yq_config[:acnt_no], # 收钱账号
        date: Time.current.strftime('%F'),
        amount: (amount.to_d / 100)
      } + yq_config.symbolize_keys.slice(:client_id, :user_id, :user_password) + self.slice(:trnId, :insId, :remarks)
      xml = format(XML_TPL, data)
      url = CMBC_AUTH_URL_TMPL % yq_config[:auth_url]
      response = HTTParty.post url, body: xml.encode('GBK')
      r = Hash.from_xml(response.body.sub('GB2312', 'GBK'))

      cmbc_status_doc = r.dig('CMBC', 'responseHeader', 'status')
      app_raise(:cmbc_resp_err) if cmbc_status_doc.nil?

      doc = {
        status:      cmbc_status_doc['code'] == '0' ? 2 : 3,
        debug_cmbc:  r,
        status_info: cmbc_status_doc.values.join(',')
      }
      update doc

      doc[:status] == 2 && commit_deduct_succ
    end

    def commit_deduct_succ
      ad = self
      m = merchant # 收钱的商户
      target_m = target_merchant # 付钱的目标商户
      BalanceAccount.log(
        biz_id:      ad.id,
        biz_type:    11,
        amount:      -ad.amount,
        trade_at:    ad.created_at,
        merchant_id: target_m.id,
        account_type: ad.deduct_type
      )
      BalanceAccount.log(
        biz_id:      ad.id,
        biz_type:    11,
        amount:      ad.amount,
        trade_at:    ad.created_at,
        merchant_id: m.platform_merchant_id,
        account_type: ad.deduct_type
      )
    end

  end
end
