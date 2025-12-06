# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Gzjszx < self

      # CONF = {
      # }

      def self.download(w_date = Date.yesterday)
        pr_codes = PayRoute::Gzjszx.where({}).distinct(:initiator_code)

        pr_codes.each do |code|
          arr = []
          url = PayROute::Gzjszx::URL + '/bill/download.json'
          doc = {
            billDate: w_date.beginning_of_day.to_i.to_s + '000',
            initiatorCode: code,
          }
          begin
            resp = HTTParty.post(url, body: doc.to_json, headers: { 'Content-Type' => 'application/json' })
          rescue
            resp = nil
          end
          if resp.present?
            resp.body.to_s.split(/\n/).each_with_index{ |d, i| arr << d if i > 0 }
            make_details(arr, w_date) if arr.length > 0
          end
        end
      end

      DETAIL_DICT = {
        ch_trade_id:         '交易序号',
        delegate_date:       '委托日期',
        settle_date:         '清算日期',
        uid:                 '用户编号',
        org_code:            '发起方代码（收费机构代码）',
        org_branch_code:     '发起方分支代码',
        rec_code:            '接收方代码（付款清算行行号）',
        rec_branch_code:     '接收方分支代码（付款人开户行行号）',
        account:             '付款人账号',
        name:                '付款人名称',
        business_type:       '业务种类',
        trade_id:            '合同（协议）号',
        total_fee:           '金额',
        trade_fee:           '手续费',
        mac:                 '密押（MAC）',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.split('|').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            next if k.to_s.start_with?('_')
            v = fv.presence&.strip
            # if k =~ /_fee$/i && v
            #   v = v.to_s.to_cent
            # end
            h[k] = v
          end
          next unless h[:trade_id]
          # 暂时只有成功，冲正的不会在对账单中
          h[:trade_state] = 0 # 支付成功
          h[:pay_order_id] = PayOrder.where(self_trade_id: h[:trade_id]).first&._id

          doc = h + { w_date: w_date }
          self.Constget('success').create! doc
        end
      end

      def self.wirte_pooul_bill(w_date)
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          bill_info = ub.except(%i[_id _type])

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          # 上游没有返回trade_at，取pay_order中的创建时间
          order_info = order_info + { trade_at: ub.pay_order.created_at }
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          # pbs_arr << pbs
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Gzjszx)
        end
        # pbs_arr.each { |ub| ub.make_summary }
      end

    end
  end
end
