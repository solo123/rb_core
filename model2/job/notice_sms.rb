# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Job
    class NoticeSms < self
      field :mobile, type: String
      field :notice_type, type: Integer
      field :merchant_id, type: String

      validates_format_of :mobile, with: PhoneRegexp, message: '手机号码非法!'
      validates_inclusion_of :notice_type, in: [1, 2, 3, 4]

      class << self
        alias send! make_job!
      end

      def self.ali_config
        MyEnv[:ali_sms]
      end

      USE_FOR = {
        1 => 13, # 提前提醒
        2 => 13, # 当天提醒
        3 => 13, # 逾期提醒
        4 => 12, # 账户开通
      }

      def perform!
        m = Merchant.find(self[:merchant_id])
        pm = m.tenant_merchant? ? m.platform_merchant : m
        pm[:subject] ||= 13 # 如果平台商户没存，取分销易
        if pm[:subject] == 15 || pm[:subject] == 12 # 贷易还 或者 货拉拉
          Job::HlSms.make_job!(mobile: mobile, subject: pm[:subject], message_type: USE_FOR[notice_type], notice_type: notice_type, merchant_id: self[:merchant_id], co_id: self[:co_id])
          job_succ
        else
          app_config = AppConfig.get_config(pm[:subject], USE_FOR[notice_type])
          # 这里一定要有app_config
          data = comb_params(app_config[:template_id])
          # if self.notice_type.in?([1, 2, 3])
          #   # 赊销相关通知
          #   data = self.slice(:co_id, :surplus_fee, :total_fee)
          # elsif self.notice_type == 4
          #   # 商户开通时给管理员发通知
          #   data = self.slice(:platform_short_name, :user_name)
          # end
          sms_params = {
            'AccessKeyId'      => ali_config[:access_id],
            'Action'           => 'SendSms',
            'Format'           => 'JSON',
            'PhoneNumbers'     => mobile,
            'RegionId'         => 'cn-hangzhou',
            'SignName'         => app_config[:sign_name],
            'SignatureMethod'  => 'HMAC-SHA1',
            'SignatureNonce'   => nonce_str,
            'SignatureVersion' => '1.0',
            'TemplateCode'     => app_config[:template_id],
            'TemplateParam'    => data.to_json,
            'Timestamp'        => Time.now.utc.strftime("%FT%TZ"),
            'Version'          => '2017-05-25',
          }
          sms_params['Signature'] = _sign(sms_params)
          # {:Message=>"OK", :RequestId=>"C14B592A-CCE3-4F9B-9189-5898E12B7734", :BizId=>"180410613667529599^0", :Code=>"OK"}
          AsyncHttp.get(ali_config[:sms_url], query: sms_params).notify(self)

          callback do |http|
            if Json(http.response)[:Code] == 'OK'
              job_succ
            else
              job_fail debug_doc: req_debug_info(http)
            end
          rescue
            job_fail debug_doc: ex_debug_info($!)
          end

          errback do |debug_doc|
            job_fail debug_doc: debug_doc
          end
        end
      end

      def _sign(params, key_secret = ali_config[:access_secret])
        key = key_secret + '&'
        sign_str = 'GET' + '&' + _escape('/') + '&' + _escape(params.sort.to_h.to_qstr)
        Base64.encode64(OpenSSL::HMAC.digest('SHA1', key, sign_str)).chomp
      end

      # 对字符串进行 PERCENT 编码
      def _escape(input)
        Rack::Utils.escape input
      end

      def comb_params template_id
        case template_id
        when 'SMS_163052400' # 提醒短信 - 账单提醒【分销易】
          co = CreditOrder.find(co_id)
          {
            co_id: (co.try(:mch_credit_id) || co.id),
            total_fee: co.total_fee.to_yuan,
            surplus_fee: co.surplus_fee.to_yuan,
          }
        when 'SMS_166376055' # 账户开通通知-测试环境【分销易】
          m = Merchant.find(self[:merchant_id])
          pm = m.tenant_merchant? ? m.platform_merchant : m
          {
            platform_short_name: pm.dig(:business, :short_name),
            user_name: mobile,
          }
        when 'SMS_167041005' # 账户开通通知-生产环境【分销易】
          m = Merchant.find(self[:merchant_id])
          pm = m.tenant_merchant? ? m.platform_merchant : m
          {
            platform_short_name: pm.dig(:business, :short_name),
            user_name: mobile,
          }
        when 'SMS_170155518' # 提醒短信-账单提醒（租赁e缴款）
          m = Merchant.find(self[:merchant_id])
          co = CreditOrder.find(co_id)
          {
            rent_sign: m.dig(:partner_mch_id),
            owner_name: m.dig(:owner, :name),
            total_fee: co.total_fee.to_yuan,
            surplus_fee: co.surplus_fee.to_yuan,
          }
        when 'SMS_170180350' # 账户开通通知-生产环境（租赁e缴款）
          m = Merchant.find(self[:merchant_id])
          pm = m.tenant_merchant? ? m.platform_merchant : m
          {
            platform_name: pm.dig(:business, :short_name),
            owner_name: m.dig(:owner, :name),
            owner_mobile: m.dig(:owner, :mobile),
          }
        when 'SMS_170181010' # 账户开通通知-生产环境（美宝易）
          m = Merchant.find(self[:merchant_id])
          pm = m.tenant_merchant? ? m.platform_merchant : m
          {
            platform_name: pm.dig(:business, :short_name),
            owner_name: m.dig(:owner, :name),
            owner_mobile: m.dig(:owner, :mobile),
          }
        else
        end
      end

    end
  end
end
