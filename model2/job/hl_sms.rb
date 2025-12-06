#frozen_string_literal: true

module Ns
  class Job
    class HlSms < self
      field :mobile, type: String
      field :message_type, type: Integer

      USER_NAME = 'pehd'
      PASSWORD  = 'pooul@123456'
      EPID      = '121489'
      URL       = 'http://114.255.71.158:8061'

      SIGN      = {
        12 => '【货拉拉】',
        15 => '【贷易还】',
      }

      Template = {
        # 货拉拉
        12 => {
          11 => "您的验证码为：%{verify_code}，该验证码15分钟内有效，请勿告诉他人！",
          12 => "%{tm_owner_name} 师傅您好，即日起您可以关注微信公众号HLLRZZL，点击“缴费”以及“e缴款”后使用%{mobile}登录操作缴费，如需咨询请在公众号留言。",
          13 => {
            1 => "提醒：%{tm_owner_name}师傅您好, 您有一笔车辆租金￥%{surplus_fee}元待缴，请于本月%{expire_at} 号前登录微信小程序“租赁e缴款”操作缴款。如需咨询请关注微信公众号HLLRZZL留言。",
            2 => "提醒：%{tm_owner_name}师傅您好, 您有一笔车辆租金￥%{surplus_fee}元待缴，请于今天下午4点前登录微信小程序“租赁e缴款”操作缴款。如需咨询请关注微信公众号HLLRZZL留言。",
            3 => "提醒：%{tm_owner_name}师傅您好, 您有一笔车辆租金已逾期，请于今天下午4点前缴费到账￥%{surplus_fee}元，以免逾期产生违约金以及影响个人信用记录，如需咨询请关注微信服务号：HLLRZZL。",
          }
        },
        # 贷易还
        15 => {
          11 => "您的验证码为：%{verify_code}，该验证码15分钟内有效，请勿告诉他人！",
          12 => "%{pm_short_name}：借款人%{tm_short_name}您好，您的贷易还账户已创建成功，请打开微信->搜索微信小程序“新供销农贷易还”，凭手机号：%{mobile}，登录操作缴款。",
        },
      }

      # http://114.255.71.158:8061/?username=&password=&message=ceshi&phone=13910123456&epid=111&linkid=&subcode=

      # validate do |s|
      #   errors[:phone] << '手机号个数范围:1-20个' unless s.phone.size.between?(1, 20)
      #   errors[:phone] << '有不合法手机号存在' unless s.phone.all? { |p| PhoneRegexp =~ p }
      #   errors[:message] << '短信内容长度不合法(2-300个字)' unless s.message.size.between?(2, 300)
      # end

      def perform!
        message = case message_type
        when 11 # 验证码
          format(Template[subject][message_type], { verify_code: verify_code })
        when 12 # 账户开通
          m = Merchant.find(self[:merchant_id])
          pm = m.tenant_merchant? ? m.platform_merchant : m
          format(Template[subject][message_type], { pm_short_name: pm.dig(:business, :short_name), tm_short_name: m.dig(:business, :short_name), tm_owner_name: m.dig(:owner, :name), mobile: mobile })
        when 13 # 账单提醒 货拉拉有，贷易还没有
          co = CreditOrder.find(self[:co_id])
          m = Merchant.find(self[:merchant_id])
          format(Template[subject][message_type][notice_type], { tm_owner_name: m.dig(:owner, :name), surplus_fee: co.surplus_fee.to_yuan, expire_at: co.expire_at.strftime('%Y-%m-%d') })
        end
        query = {
          username: USER_NAME,
          password: PASSWORD,
          message:  (SIGN[subject] + message).encode('GB2312'),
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

    end
  end
end
