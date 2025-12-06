#frozen_string_literal: true

module Ns
  class Job
    class NoticeMp < self

      field :merchant_id, type: String

      def perform!
        m = Merchant.find(merchant_id)

        p_ids = m.internal_parents.pluck(:_id)
        uids = MerchantUserBinding.where({ rec_subnotice: true, merchant_id: { "$in" => p_ids } }).pluck(:user_id)
        openids = SnsAccount::Wechat.in(user_id: uids).map { |s| s[:wx_mp_openid] }

        access_token = SysConfig.first[:access_token]
        i = 0
        openids.each do |openid|
          url = "https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=#{ access_token }"
          doc = {
            touser: openid,
            template_id: "UuC19MEj9lqI4ccMmVkVext4kZNIC48JXKVj4tgpMBk",
            # url: MyEnv.config[:mch_domain_url] + '/refund_notice?oper_auth_id=111',
            # miniprogram: {
            #   appid: 'wxaddb65bc55bd41de',
            #   # pagepath: "index?foo=bar"
            # },
            data: {
              first: {
                value: "您当前有账单还未结清，请及时查看",
                color: "#173177"
              },
              keyword1: {
                value: "100.00",
                color: "#173177"
              },
              keyword2: {
                value: "zxxxx",
                color: "#173177"
              },
              remark: {
                value: "确实已经付款了哦",
                color: "#173177"
              }
            }
          }
          # {
          #   "errcode": 0,
          #   "errmsg": "ok",
          #   "msgid": 984598259987382273
          # }
          result = HTTParty.post(url, body: doc.to_json)
          Debug.log(title: 'notice_mp_err', job_id: id, i: i, r: result) if result[:errcode] != 0
          i = i + 1
        end
        job_succ
      rescue
        job_fail debug_doc: ex_debug_info($!)
      end

    end
  end
end
