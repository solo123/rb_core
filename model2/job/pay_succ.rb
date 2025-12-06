#frozen_string_literal: true

module Ns
  class Job
    class PaySucc < self

      field :mod, type: Integer # 1: pay_order, 2: cmbc_fund
      field :biz_id, type: BSON::ObjectId

      def get_type_desc pay_type
        return '刷卡' if pay_type['bank_card']
        return '微信' if pay_type['wechat']
        return '支付宝' if pay_type['alipay']
      end

      def perform!
        if mod == 1
          biz = PayOrder.find(biz_id)
          total_fee = biz.total_fee.to_yuan
          type_desc = get_type_desc(biz.pay_type)
          trade_at = biz.updated_at
        else
          biz = CmbcFund.find(biz_id)
          total_fee = biz.tran_amount_fee.to_yuan
          type_desc = '转账'
          trade_at = biz.created_at
        end
        m = biz.merchant
        pm = m.tenant_merchant? ? m.platform_merchant : m

        p_ids = m.internal_parents.pluck(:_id)
        r_ids = m.related_merchant_ids
        mids = (p_ids + r_ids) << m.id
        # 微信公众号通知
        uids = MerchantUserBinding.where({ rec_subnotice: true, merchant_id: { "$in" => mids.uniq } }).pluck(:user_id)
        openids = SnsAccount::Wechat.in(user_id: uids).map { |s| s[:wx_mp_openid] }
        openids.compact_blank.each do |openid|
          if openid.present?
            Job::PaySuccNotice.make_job!({
              subject: pm[:subject],
              pay_succ_id: self.id,
              openid: openid,
              # platform_short_name: m.platform_merchant.dig(:business, :short_name),
              short_name: m.dig(:business, :short_name),
              total_fee: total_fee,
              type_desc: type_desc,
              trade_at: trade_at,
              retry_allowed: 5,
            })
          end
        end

        job_succ
      rescue
        job_fail debug_doc: ex_debug_info($!)
      end

    end
  end
end
