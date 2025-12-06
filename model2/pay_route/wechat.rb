#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class Wechat < self

      def basic_info
        {
          appid:      sp_appid,
          mch_id:     sp_mch_id,
          sub_mch_id: channel_mch_id
        }
      end

      def signature(doc)
        digest_md5(doc.to_signing_str + "&key=#{sp_key}")
      end

      def sign!(doc)
        doc[:nonce_str] = nonce_str
        doc.merge! sign: signature(doc)
      end

      # 商户系统对于支付结果通知的内容一定要做签名验证,
      # 并校验返回的订单金额是否与商户侧的订单金额一致，
      # 防止数据泄漏导致出现“假通知”，造成资金损失。
      # total_fee 订单总金额，单位为分
      def sign_ok?(doc)
        #puts "doc from sb is #{doc[sign_key_name]&.upcase}, our sig is #{signature(doc)}"
        if doc[:sign].present?
          doc[:sign].casecmp? signature(doc)
        else
          true
        end
      end

    end
  end
end
