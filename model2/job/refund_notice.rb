#frozen_string_literal: true

module Ns
  class Job
    class RefundNotice < self

      belongs_to :oper_auth

      def perform!
        access_token = SysConfig.first[:access_token]
        url = "https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=#{ access_token }"
        doc = {
          touser: oper_auth.recipient.sns_accounts.where(_type: 'Ns::SnsAccount::Wechat').first.wx_mp_openid,
          template_id: "4GPp9Q2XDCZqspw1_cazH4W4bbHHLUY1_OXvSFQgAiI",
          url: MyEnv.config[:mch_domain_url] + '/refund_login?oper_auth_id=' + oper_auth_id,
          # miniprogram: {
          #   appid: 'wxaddb65bc55bd41de',
          #   # pagepath: "index?foo=bar"
          # },
          data: {
            first: {
              value: "您好，您有一条新的退款授权申请需处理，请点击详情查看。",
              color: "#173177"
            },
            reason: {
              value: oper_auth[:refund_desc],
              color: "#173177"
            },
            refund: {
              value: (oper_auth[:refund_fee].to_s.to_d / 100).to_s,
              color: "#173177"
            },
            remark: {
              value: "备注：如有疑问，请咨询分销易客服。",
              color: "#173177"
            }
          }
        }
        AsyncHttp.json_post(url, body: doc).notify(self)
        callback do |http|
          r = Json(http.response)
          if r[:errcode] == 0
            job_succ
          else
            job_fail debug_doc: result
          end
        end

        errback do |debug_doc|
          job_fail debug_doc: debug_doc
        end
      end

    end
  end
end
