#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Job
    class PonyEmail < self
      field :email, type: String
      field :verify_code, type: String, default: -> { rand(100000..999999) }
      field :verify_type, type: Integer, default: 0
      validates_format_of :email, message: '邮箱格式不正确!', with: EmailRegexp #, :on => :create
      validates_inclusion_of :verify_type, in: [0, 1, 2]

      # TTL = 10.days #mins
      TTL = 15.minutes
      # Templ = {
      #     0 => {
      #         subject: '请查收您的验证码【普尔瀚达】',
      #         body: '您的验证码为：%{code}，该验证码15分钟内有效，请勿告诉他人！	通用验证码'
      #     },
      #     1 => {
      #         subject: '请绑定您的商户【普尔瀚达】',
      #         body: '您正在绑定商户，请点击链接注册或登录， http://mm.pooulcloud.cn/login?binding_code=%{code}	'
      #     },
      #     2 => {
      #         subject: '请点击链接，激活帐号【普尔瀚达】',
      #         body: 'http://mm.pooulcloud.cn/verify?verify_code=%{code}'
      #     }
      # }
      def perform!
        op = -> {
          # Pony option inherited from app_config.rb
          c = MyEnv[:email_templ][verify_type]
          Pony.mail(
            :to      => self.email,
            :subject => c[:subject],
            :body    => c[:body] % {code: verify_code},
          )
        }

        cb = ->(*_args) { job_succ }
        eb = ->(ex) { job_fail status: 'ex', debug_doc: ex_debug_info(ex) }

        EM.defer op, cb, eb
      end

      class << self
        alias send! make_job!

        def verify_ok?(param)
          where(email: param[:email], verify_code: param[:verify_code], verify_type: param[:verify_type], :created_at.gt => TTL.ago).exists?
        end

        def verify_ok!(param)
          app_raise :verify_code_err unless verify_ok?(param)
        end

        def must_be_user_email_check!(email)
          app_raise :unknown_user_email unless email && User.where(email: email).exists?
        end
      end

    end
  end
end

__END__
0	请查收您的验证码【普尔瀚达】	您的验证码为：${code}，该验证码15分钟内有效，请勿告诉他人！	通用验证码
1	请绑定您的商户【普尔瀚达】	您正在绑定商户，请点击链接注册或登录，
http://dashboard.pooulcloud.cn/login?binding_code=${code}	用户绑定商户
