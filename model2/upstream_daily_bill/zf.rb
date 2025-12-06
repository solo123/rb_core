# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class UpstreamDailyBill
    class Zf < self

      # 暂时以我们自己的pay_order为准，所以现在用这个方法生成detail
      def self.wirte_bill(w_date)
        from = w_date
        to = w_date.tomorrow
        PayOrder::Zf.in(trade_state: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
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
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zf)
        end
        RefundOrder::Zf.in(refund_status: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |ro|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zf)
        end
      end

    end

  end
end
