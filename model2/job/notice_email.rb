#frozen_string_literal: true

module Ns
  class Job
    class NoticeEmail < self
      field :email, type: String
      field :notice_type, type: Integer

      validates_format_of :email, message: '邮箱格式不正确!', with: EmailRegexp #, :on => :create
      validates_inclusion_of :notice_type, in: [1, 2, 3]

      Templ = {
        # 赊销账单提醒 提前三天、提前一天
        1 => {
          subject: '来自%{short_name}分销易系统的提醒',
          html_body: '<h3>来自%{short_name}分销易系统的提醒：</h3>
                      <p>您好，您的赊销帐单%{co_id}距离还款期还剩下%{surplus_day}天，目前帐单依然有%{surplus_fee}元未结清，请及时归还帐款。
                      感谢您的配合。</p>
                      <img src="https://img.pooul.com/pooul_logo_0410.jpg" width=139 height=20/>'
        },
        # 赊销账单提醒 当天
        2 => {
          subject: '来自%{short_name}分销易系统的提醒',
          html_body: '<h3>来自%{short_name}分销易系统的提醒：</h3>
                      <p>您好，您的赊销帐单%{co_id}今日到期，目前帐单依然有%{surplus_fee}元未结清，请及时归还帐款。
                      感谢您的配合。</p>
                      <img src="https://img.pooul.com/pooul_logo_0410.jpg" width=139 height=20/>'
        },
        # 赊销账单提醒 逾期
        3 => {
          subject: '来自%{short_name}分销易系统的提醒',
          html_body: '<h3>来自%{short_name}分销易系统的提醒：</h3>
                      <p>您好，您的赊销帐单%{co_id}已逾期，本应%{expire_at}归还%{total_fee}元，目前帐单依然有%{surplus_fee}元未结清，现已逾期超过%{over_day}天，请及时归还帐款。
                      感谢您的配合。</p>
                      <img src="https://img.pooul.com/pooul_logo_0410.jpg" width=139 height=20/>'
        },
      }

      def perform!
        op = -> {
          # Pony option inherited from app_config.rb
          c = Templ[notice_type]
          data = self.slice(:short_name, :co_id, :surplus_day, :over_day, :surplus_fee, :expire_at, :total_fee)
          Pony.mail(
            :to      => self.email,
            :subject => c[:subject] % data,
            :html_body    => c[:html_body] % data
          )
        }

        cb = ->(*_args) { job_succ }
        eb = ->(ex) { job_fail status: 'ex', debug_doc: ex_debug_info(ex) }

        EM.defer op, cb, eb
      end

      class << self
        alias send! make_job!
      end

    end
  end
end
