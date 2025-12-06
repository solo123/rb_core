#frozen_string_literal: true

module Ns
  class Job
    class PaySuccNotice < self

      belongs_to :pay_succ

      def perform!
        if self[:subject].to_i == 21
          template_id = '5kD4z1wjLmw7-5iChy7LMKeTHrEBSJfDoautKuu2WLM'
          access_token = SysConfig.first[:access_token_snb]
        else
          template_id = 'AinfZIO2duKNquTcPUa_B3Nfl_o0N8L8ElqrcNo8NvI'
          access_token = SysConfig.first[:access_token]
        end
        url = "https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=#{ access_token }"
        doc = {
          touser: openid,
          template_id: template_id,
          # url: MyEnv.config[:mch_domain_url] + '/refund_login?oper_auth_id=' + oper_auth_id,
          # miniprogram: {
          #   appid: 'wxaddb65bc55bd41de', # 只能用生产的小程序appid
          #   # pagepath: "index?foo=bar"
          # },
          data: {
            first: {
              value: "支付通知",
              color: "#173177"
            },
            keyword1: {
              value: short_name,
              color: "#173177"
            },
            keyword2: {
              value: total_fee,
              color: "#DC143C"
            },
            keyword3: {
              value: type_desc,
              color: "#173177"
            },
            keyword4: {
              value: updated_at.strftime('%F %T'),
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
            email_to(r)
            job_fail debug_doc: r
            # 常见错误码
            # {"errcode":42001,"errmsg":"access_token expired rid: 62552d0f-1035c80a-52d99630"}
            # {"errcode":40001,"errmsg":"invalid credential, access_token is invalid or not latest rid: 6255655d-1e479f67-314f60f7"}
            # {"errcode":43004,"errmsg":"require subscribe rid: 6256293d-27a4ac79-782d96bc"}
            # {"errcode":40003,"errmsg":"invalid openid rid: 62561911-5bb255b9-701fa937"}
            if r[:errcode] == 43004 || r[:errcode] == 40003
              # 直接不重发了，重试改为-1
              update(retry_allowed: -1)
            end
          end
        rescue
          email_to(ex_debug_info($!))
          job_fail debug_doc: ex_debug_info($!)
        end

        errback do |debug_doc|
          email_to(debug_doc)
          job_fail debug_doc: debug_doc
        end
      end

      def email_to debug_doc
        if retry_allowed < 0
          Pony.mail(
            :to      => 'gaobinghua@pooul.cn',
            :subject => "严重：环境: #{ (MyEnv.config[:stage] == 'production' ? '生产' : '测试') }，支付通知发送失败",
            :body    => "id为#{ id }, 报错: #{ Json(debug_doc) }\n重发链接：#{ MyEnv.https_prefix + '/debug/retry_job?k=e7bd42b14f9cf8eb14256e73&id=' + id.to_s }"
          )
        end
      end

    end
  end
end
