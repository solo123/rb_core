# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Job
    class AliSms < self
      field :mobile, type: String
      field :verify_code, type: String, default: -> { rand(100000..999999) }
      field :verify_type, type: Integer, default: 0
      field :subject, type: Integer
      field :prior, type: Integer, default: 10

      # validates :target, inclusion: {in: %w(resetpass signup), message: 'only resetpass|signup allowed'}
      validates_format_of :mobile, with: PhoneRegexp, message: '手机号码非法!'
      validates_inclusion_of :verify_type, in: [0, 1]


      # AccessId     = 'xxx'
      # AccessSecret = 'xxx'
      # SignName     = '分销易'
      # TemplateCode = 'xxx'
      # SmsUrl = 'http://dysmsapi.aliyuncs.com/'
      def self.ali_config
        MyEnv[:ali_sms]
      end

      # TTL = 10.days #mins
      TTL = 15.minutes

      # 0	SMS_135043894	您的验证码为：${code}，该验证码15分钟内有效，请勿告诉他人！	通用验证码
      # 1	SMS_135038162	您正在绑定商户，请点击链接注册或登录，
      # http://dashboard.pooulcloud.cn/login?binding_code=${code}	用户绑定商户

      # Templ = {
      #     0 => 'SMS_135043894', #您的验证码为：${code}，该验证码15分钟内有效，请勿告诉他人
      #     1 => 'SMS_136383334', #您正在绑定商户，请点击链接注册或登录， http://dashboard.pooulcloud.cn/login?binding_code=${code}
      #
      # }

      def perform!
        if self[:subject] == 15 || self[:subject] == 12
          Job::HlSms.make_job!(mobile: mobile, subject: self[:subject], message_type: 11, verify_code: verify_code)
          job_succ
        else
          app_config = AppConfig.get_config(self[:subject], 11)
          app_config = { sign_name: '分销易', template_id: 'SMS_135043894' } unless app_config
          sms_params = {
              'AccessKeyId'      => self.class.ali_config[:access_id],
              'Action'           => 'SendSms',
              'Format'           => 'JSON',
              'PhoneNumbers'     => mobile,
              'RegionId'         => 'cn-hangzhou',
              'SignName'         => app_config[:sign_name],
              'SignatureMethod'  => 'HMAC-SHA1',
              'SignatureNonce'   => nonce_str,
              'SignatureVersion' => '1.0',
              'TemplateCode'     => app_config[:template_id],
              'TemplateParam'    => {code: verify_code}.to_json,
              'Timestamp'        => Time.now.utc.strftime("%FT%TZ"),
              'Version'          => '2017-05-25',
          }
          sms_params['Signature'] = _sign(sms_params)
          # {:Message=>"OK", :RequestId=>"C14B592A-CCE3-4F9B-9189-5898E12B7734", :BizId=>"180410613667529599^0", :Code=>"OK"}
          AsyncHttp.get(self.class.ali_config[:sms_url], query: sms_params).notify(self)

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

      def _sign(params, key_secret = self.class.ali_config[:access_secret])
        key = key_secret + '&'
        sign_str = 'GET' + '&' + _escape('/') + '&' + _escape(params.sort.to_h.to_qstr)
        Base64.encode64(OpenSSL::HMAC.digest('SHA1', key, sign_str)).chomp
      end

      # 对字符串进行 PERCENT 编码
      def _escape(input)
        Rack::Utils.escape input
      end

      class << self
        alias send! make_job!

        def verify_ok?(param)
          where(mobile: param[:mobile], verify_code: param[:verify_code], verify_type: param[:verify_type], :created_at.gt => TTL.ago).exists?
        end

        def verify_ok!(param)
          app_raise :verify_code_err unless verify_ok?(param)
        end

        def must_be_user_mobile_check!(mobile)
          app_raise :unknown_user_mobile unless mobile && User.where(mobile: mobile).exists?
        end
      end

    end
  end
end

