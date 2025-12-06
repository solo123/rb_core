# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Zt < self

      # require 'net/ftp'

      # CONF = {
      #   ip:    '115.182.208.135',
      #   port:  '21',
      #   fname: '/js/websites/data/zt_bills/%s.csv',
      # }

      # def self.download(w_date = Date.yesterday)
      #   pr_ids = PayOrder::Zt.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
      #   keys = PayRoute.in(id: pr_ids).pluck(:bill_user, :bill_pwd).uniq

      #   arr = []
      #   keys.each do |key|
      #     arr << up_request(w_date, key)
      #   end

      #   make_details(arr, w_date)
      # end

      # def self.up_request w_date, key
      #   remote_file = "#{ w_date.year }/#{ w_date.strftime('%Y%m%d') }.txt"
      #   local_file = CONF[:fname] % (key[:bill_user] + '-' + w_date.strftime('%Y%m%d'))
      #   arr = []
      #   # 使用ftp获取对账单
      #   ftp = Net::FTP.new(CONF[:ip])
      #   ftp.login(key[:bill_user], key[:bill_pwd])
      #   ftp.get(remote_file, local_file)
      #   ftp.close
      #   File.open(local_file, "r") do |f|
      #     f.each_line do |line|
      #       data = line.split('|')
      #       arr << data if data.length == 13 # 7列数据是汇总，13列数据是明细
      #     end
      #   end
      #   arr
      # end

      # DETAIL_DICT = {
      #   client_time:         '客户端时间',
      #   platmerid:           '平台商户号',
      #   merid:               '商户号',
      #   trade_id:            '商户上送流水号',
      #   trade_type:          '交易类型',
      #   agent_id:            '支付方式',
      #   total_fee:           '订单金额（元）',
      #   settle_fee:          '实付金额（元）',
      #   trade_fee:           '手续费',
      #   resp_code:           '响应码',
      #   resp_msg:            '响应信息',
      #   trade_at:            '交易完成时间',
      #   ori_trade_id:        '原交易流水号',
      # }
      # DETAIL_KEYS = DETAIL_DICT.keys
      # def self.make_details(arr, w_date)
      #   arr.each do |line|
      #     h = {}

      #     line.each_with_index do |fv, n|
      #       k = DETAIL_KEYS[n]
      #       v = fv
      #       if k =~ /_fee$/i && v
      #         v = v.to_s.to_cent
      #       end
      #       h[k] = v
      #     end
      #     if h[:ori_trade_id].blank?
      #       h[:trade_state] = 0 # 支付成功
      #       h[:pay_order_id] = PayOrder.where(self_trade_id: h[:trade_id]).first&._id
      #     else
      #       h[:trade_state] = 1 # 转入退款
      #       ro = RefundOrder.where(self_refund_id: h[:trade_id]).first
      #       h[:refund_order_id] = ro&._id
      #       h[:pay_order_id] = ro&.pay_order_id
      #     end

      #     if h[:refund_order_id]
      #       fee = h.delete(:total_fee)
      #       h[:refund_fee] = fee
      #     end

      #     doc = h + { w_date: w_date }
      #     self.Constget(h[:refund_order_id] ? 'refund' : 'success').create! doc
      #   end
      # end

      # def self.wirte_pooul_bill(w_date)
      #   #只会存在一条记录
      #   of_date(w_date).includes(:pay_order).each do |ub|
      #     next unless ub.pay_order?
      #     bill_info = ub.except(%i[_id _type])

      #     po = ub.pay_order
      #     m = po.merchant
      #     order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
      #     pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:platmerid], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])

      #     pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zt)
      #   end

      # end

      # 暂时以我们自己的pay_order为准，所以现在用这个方法生成detail
      def self.wirte_bill(w_date)
        from = w_date
        to = w_date.tomorrow
        PayOrder::Zt.in(trade_state: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zt)
        end
        RefundOrder::Zt.in(refund_status: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |ro|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zt)
        end
      end

    end
  end
end
