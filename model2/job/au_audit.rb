#frozen_string_literal: true

module Ns
  class Job
    class AuAudit < self

      field :merchant_id, type: String
      field :receivers, type: String
      # field :audit_status, type: String
      # field :audit_at, type: String

      AUDIT_DESC = {
        0 => '审核通过',
        1 => '等待审核中',
        2 => '审核拒绝',
      }

      def perform!
        m = Merchant.find(merchant_id)

        if self[:receivers].to_s == 'self'
          mub = MerchantUserBinding.where({ merchant_id: self[:commit_mid], user_id: self[:commit_uid] }).first
          if mub.try(:rec_au_audit)
            openids = SnsAccount::Wechat.where(user_id: self[:commit_uid]).map { |s| s[:wx_mp_openid] }
          else
            openids = []
          end
        else
          pm = m.tenant_merchant? ? m.platform_merchant : m
          uids = MerchantUserBinding.where({ rec_au_audit: true, merchant_id: pm.id }).or(
            { is_admin: true },
            { is_admin: false, lack_privs: { '$ne' => 124 } }
          ).pluck(:user_id)
          openids = SnsAccount::Wechat.in(user_id: uids).map { |s| s[:wx_mp_openid] }
        end

        access_token = SysConfig.first[:access_token]
        i = 0
        openids.each do |openid|
          url = "https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=#{ access_token }"
          if self[:receivers] == 'self'
            if self[:audit_status].to_i != 1
              commit_m = Merchant.find(commit_mid)
              # 审核通过或拒绝
              first_str = "您好，【#{ commit_m.dig(:business, :short_name) }】，审核员已审核【#{ m.dig(:business, :short_name) }】的资料"
            else
              # 初次提交，发给提交者
              first_str = "您好，【#{ short_name }】。您已为【#{ m.dig(:business, :short_name) }】提交资料"
            end
          else
            # 初次提交，发给平台审核员
            first_str = "您好，【#{ short_name }】已为【#{ m.dig(:business, :short_name) }】提交资料，请进入分销易付款人审核列表处理"
          end
          doc = {
            touser: openid,
            template_id: "9tC1yIxlkykGvaXA4pWb5_2Af2EATZVlmZVp2D3ElPk",
            # url: MyEnv.config[:mch_domain_url] + '/refund_notice?oper_auth_id=111',
            # miniprogram: {
            #   appid: 'wxaddb65bc55bd41de',
            #   # pagepath: "index?foo=bar"
            # },
            data: {
              first: {
                value: first_str,
                color: "#000"
              },
              keyword1: {
                value: "付款人资料",
                color: "#000"
              },
              keyword2: {
                value: AUDIT_DESC[self[:audit_status].to_i],
                color: "#000"
              },
              keyword3: {
                value: self[:audit_at],
                color: "#000"
              },
              remark: {
                value: "感谢您的支持！" + (self[:audit_status].to_i == 2 ? '请前往系统查看拒绝理由。' : ''),
                color: "#000"
              }
            }
          }
          # {
          #   "errcode": 0,
          #   "errmsg": "ok",
          #   "msgid": 984598259987382273
          # }
          result = Json(HTTParty.post(url, body: doc.to_json).body)
          Debug.log(title: 'au_audit_err', job_id: id, i: i, r: result) if result[:errcode] != 0
          i = i + 1
        end
        job_succ
      rescue
        job_fail debug_doc: ex_debug_info($!)
      end

    end
  end
end
