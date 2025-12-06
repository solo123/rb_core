# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Snb < self

      # 暂时以我们自己的pay_order为准，所以现在用这个方法生成detail
      def self.wirte_bill(w_date)
        from = w_date
        to = w_date.tomorrow
        PayOrder::Snb.in(trade_state: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
          # 先进行担保消费的确认
          m = po.merchant
          pm = m.platform_merchant
          transCode = 'snb.confirm.guarantee.consumption'
          now = Time.current
          self_confirm_id = pm[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5)
          if po.trade_state == 0
            confirm_fee = po.total_fee
          else
            all_refund_fee = RefundOrder::Snb.in(refund_status: [0, 1]).where(pay_order_id: po.id).sum(:refund_fee)
            confirm_fee = po.total_fee - all_refund_fee
          end
          po.update!(self_confirm_id: self_confirm_id)
          if confirm_fee == 0
            result = { ret: true }
          else
            payload = {
              merchantId: pm[:snb_config][:merchant_no], # 商户编号
              platformcd: pm[:snb_config][:platform_no], # 平台编号
              transType: '1', # 1 确认，2 撤销
              orgReqDate: po.created_at.strftime('%Y%m%d'),# 原请求日期
              orgChannelSerialNo: po[:self_trade_id], # 原请求流水号
              transAmt: confirm_fee.to_yuan, # 交易金额
              # memo: '', # 摘要
            }.compact_blank
            result = SnbUtils.req(transCode, payload, pm)
          end
          if result[:ret]
            po.update!(confirmed: true)
            # 确认成功后，生成detail
            bill_info = {
              trade_at: po.created_at,
              tally_date: po.created_at.strftime('%F'),
              out_trade_id: nil,
              trade_state: 0,
              pay_order_id: po.id,
              total_fee: po.total_fee,
              channel_name: nil,
              w_date: w_date
            }
            m = po.merchant
            order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] } + { confirm_fee: confirm_fee }
            pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
            pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Snb)
          else
            Pony.mail(
              :to      => 'gaobinghua@pooul.cn',
              :subject => "严重：环境: #{ MyEnv.config[:stage] }，苏宁-对账单，支付单异常",
              :body    => "苏宁-对账单，支付单异常，snb_confirm_err，当前日期：#{ w_date.strftime('%F') }",
            )
            Debug.log(title: 'snb_bill_confirm_err', pay_order_id: po.id, result: result)
          end
        end
        RefundOrder::Snb.in(refund_status: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |ro|
          # 有确认消费成功，才生成相应退款的detail
          if ro.pay_order[:confirmed]
            po = ro.pay_order
            bill_info = {
              trade_at: po.created_at,
              tally_date: po.created_at.strftime('%F'),
              out_trade_id: nil,
              trade_state: 1,
              refund_order_id: ro.id,
              pay_order_id: po.id,
              refund_fee: ro.refund_fee,
              channel_name: nil,
              w_date: w_date
            }
            m = po.merchant
            order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
            pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
            pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Snb)
          else
            Pony.mail(
              :to      => 'gaobinghua@pooul.cn',
              :subject => "严重：环境: #{ MyEnv.config[:stage] }，苏宁-对账单，退款单异常",
              :body    => "苏宁-对账单，退款单异常，snb_pay_order_not_confirmed，当前日期：#{ w_date.strftime('%F') }",
            )
            Debug.log(title: 'snb_bill_pay_order_not_confirmed', refund_order_id: ro.id, pay_order_id: ro.pay_order_id)
          end
        end
      end

    end
  end
end
