#frozen_string_literal: true

module Ns
  class SmsJob
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:SmsJob) }
    field :status, type: String, default: 'new' # %w(new pending succ fail ex)
    field :prior, type: Integer, default: 20 # 任务处理的优先级,从低到高处理.
    # field :time_elapsed, type: Float
    field :retry_allowed, type: Integer, default: 0
    field :debug, type: Hash

    field :platform_merchant_id, type: String
    field :merchant_id, type: String
    field :mobile, type: String
    field :sms_type, type: Integer
    field :sms_template_id, type: Integer

    index({ status: 1, updated_at: 1 })
    index({ created_at: 1 })
    index({ platform_merchant_id: 1, created_at: 1 })

    belongs_to :merchant
    belongs_to :platform_merchant
    belongs_to :sms_template

    before_create do |s|
      s[:platform_merchant_id] = s.merchant[:platform_merchant_id]
      # 检查次数，先扣
      mc = MerchantConfig.find_by(merchant_id: s[:platform_merchant_id])
      mc.reload
      if mc.try(:sms_count).to_i <= 0
        s[:status] = 'fail'
        s[:retry_allowed] = -1
        s[:debug] = { desc: 'sms_count次数不够' }
      else
        mc.update!(sms_count: mc.try(:sms_count).to_i - 1)
      end
    end

    class << self
      def fetch_one_and_start
        # fixme: con-current issue?
        job = self.gte(retry_allowed: 0).or(
          {:status.in => ['new', 'fail']},
          {:status => 'pending', :updated_at.lt => 30.seconds.ago}
        ).asc(:prior)
          .find_one_and_update(
            {
              :$set => {status: 'pending', updated_at: Time.current},
              # :$inc => {retry_allowed: -1}
            },
            return_document: :after
          )

        job.tap { |s| s&.start }
        #return job|nil
      end

      def make_job(hash)
        create! hash
      end

      # 供子类任务继承后,调用“立即”任务
      def make_job!(hash)
        make_job(hash.merge(status: 'pending')).start  # fixme: retry_allowed should -1
      end
    end #end class methods

    def start
      time_marked! #测网络耗时
      inc retry_allowed: -1
      perform!
    rescue => ex
      job_fail status: 'ex', debug_doc: ex_debug_info(ex)
    end
    
    def job_succ(status: 'succ', debug_doc: nil)
      _update_status(status, debug_doc)
    end
    
    def job_fail(status: 'fail', debug_doc: nil)
      _update_status(status, debug_doc)
      # 返还短信次数
      mc = platform_merchant.merchant_config
      mc.reload
      mc.update!(sms_count: mc.try(:sms_count).to_i + 1)
    end

    def _update_status(status, debug_doc)
      r = {status: status, debug: debug_doc}.time_elapsed!(self)
      update r
    end

    def perform!
      if sms_type == 1 # 1: 入驻商户开通
        m = Merchant.find(self[:merchant_id])
        pm = m.tenant_merchant? ? m.platform_merchant : m
        sms_template = SmsTemplate.enabled.find_by(sms_type: sms_type, platform_merchant_id: pm.id)
        self.update!(sms_template_id: sms_template.id)
        sign_name = sms_template.sign_name
        content_hash = {
          tm_short_name: m.dig(:business, :short_name),
          tm_owner_name: m.dig(:owner, :name),
          tm_owner_mobile: mobile,
        }
        content = format(sms_template.content, content_hash)
      elsif sms_type == 2 # 2: 账单通知（包括逾期前，逾期，逾期后）
        co = CreditOrder.find(self[:co_id])
        m = Merchant.find(self[:merchant_id])
        pm = m.tenant_merchant? ? m.platform_merchant : m
        send_date = (co.expire_at - Date.current).to_i
        send_date = 10000 if send_date < -4 # 检查是否要到期后还要发
        send_time = Time.current.strftime('%H').to_i > 12 ? 16 : 10
        sms_template = SmsTemplate.enabled.find_by(sms_type: sms_type, platform_merchant_id: pm.id, send_date: send_date, send_time: send_time)
        self.update!(sms_template_id: sms_template.id)
        sign_name = sms_template.sign_name
        content_hash = {
          tm_short_name: m.dig(:business, :short_name),
          tm_owner_name: m.dig(:owner, :name),
          credit_id: (co.mch_credit_id || co.id),
          surplus_fee: co.surplus_fee.to_yuan,
          expire_at: co.expire_at.strftime('%Y-%m-%d'),
        }
        content = format(sms_template.content, content_hash)
      end
      # 发送部分
      case sms_template[:channel_type].to_i
      when 1
        lh95(sign_name, content)
      when 2
        aliyun(sign_name, content_hash, sms_template, pm)
      when 3
        wanheng(sign_name, content)
      else
      end
    end

    # 鸿联九五的常量
    USER_NAME = 'pehd'
    PASSWORD  = 'pooul@123456'
    EPID      = '121489'
    URL       = 'http://114.255.71.158:8061'

    # 鸿联九五的发送接口
    def lh95 sign_name, content
      query = {
        username: USER_NAME,
        password: PASSWORD,
        message:  ("【#{ sign_name }】" + content).encode('gb18030'),
        phone:    self.mobile,
        epid:     EPID,
        linkid:   id,
        subcode:  '11'
      }

      AsyncHttp.post(URL + '?' + query.to_param, query: {}).notify(self)

      callback do |http|
        if http.response.strip == '00'
          job_succ
        else
          job_fail debug_doc: req_debug_info(http)
        end
      end

      errback do |debug_doc|
        job_fail debug_doc: debug_doc
      end
    end

    # 阿里云的常量
    AliyunSmsUrl = 'http://dysmsapi.aliyuncs.com/'

    # 阿里云签名
    def aliyun_sign(params, key_secret)
      key = key_secret + '&'
      sign_str = 'GET' + '&' + aliyun_escape('/') + '&' + aliyun_escape(params.sort.to_h.to_qstr)
      Base64.encode64(OpenSSL::HMAC.digest('SHA1', key, sign_str)).chomp
    end

    # 对字符串进行 PERCENT 编码
    def aliyun_escape(input)
      Rack::Utils.escape input
    end

    # 阿里云的发送接口
    def aliyun sign_name, content, sms_template, pm
      mc = pm.merchant_config
      sms_params = {
        'AccessKeyId'      => mc[:aliyun_access_key_id],
        'Action'           => 'SendSms',
        'Format'           => 'JSON',
        'PhoneNumbers'     => self.mobile,
        'RegionId'         => 'cn-hangzhou',
        'SignName'         => sign_name,
        'SignatureMethod'  => 'HMAC-SHA1',
        'SignatureNonce'   => nonce_str,
        'SignatureVersion' => '1.0',
        'TemplateCode'     => sms_template[:aliyun_template_code],
        'TemplateParam'    => content.to_json,
        'Timestamp'        => Time.now.utc.strftime("%FT%TZ"),
        'Version'          => '2017-05-25',
      }
      sms_params['Signature'] = aliyun_sign(sms_params, mc[:aliyun_access_key_secret])
      # {:Message=>"OK", :RequestId=>"C14B592A-CCE3-4F9B-9189-5898E12B7734", :BizId=>"180410613667529599^0", :Code=>"OK"}
      AsyncHttp.get(AliyunSmsUrl, query: sms_params).notify(self)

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

    # 万恒的常量
    WANHENG_PUBLIC_KEY = 'b503-2f74'
    WANHENG_KEY        = 'ba3d-1772-432e-bb42-63b9'
    WANHENG_URL        = 'http://sms.wanhengtech.com:10010/api/1.0/sendSmsByContent'

    # 万恒发送接口
    def wanheng sign_name, content
      doc = {
        publicKey: WANHENG_PUBLIC_KEY,
        smsType: '营销', # 固定，账户类型是营销
        phoneNumbers: self.mobile,
        smsContent: "【#{ sign_name }】#{ content }",
      }
      sign = OpenSSL::Digest::MD5.hexdigest(doc.to_json + WANHENG_KEY)
      # response = HTTParty.post(WANHENG_URL, body: doc.to_json, headers: { 'content-Type' => 'application/json', 'ContentMD5' => sign })
      # resp = Json(response.body)
      # {:orderId=>"20200918144626-bcba582d-97", :extend=>nil, :statusCode=>"0", :statusMessage=>"提交成功", :billingItems=>1}
      AsyncHttp.json_post(WANHENG_URL, body: doc, head: { 'ContentMD5' => sign }).notify(self)

      callback do |http|
        if Json(http.response)[:statusCode] == '0'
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
end


