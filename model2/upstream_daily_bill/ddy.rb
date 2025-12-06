# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Ddy < self

      # CONF = {
      #   url:   '/api/bill',
      #   zipfn: '/js/websites/data/ddy_bills/%s.zip',
      #   csvfn: '/js/websites/data/ddy_bills/%s',
      # }

      def self.download(w_date = Date.yesterday)
        pr_ids = PayOrder::Ddy.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
        prs = PayRoute.in(id: pr_ids)

        prs.each do |pr|
          arr = []
          content = get_bills(w_date, pr)
          content[:bill_data].to_s.split(/\n/).each_with_index{ |d, i| arr << d if i > 0 }
          if content[:totle_num].to_i > 0
            all_page = content[:totle_num].to_i / 100
            if all_page > 0
              (1..all_page).each do |page_no|
                more_content = get_bills(w_date, pr, page_no)
                more_content[:bill_data].to_s.split(/\n/).each_with_index{ |d, i| arr << d if i > 0 }
              end
            end
            make_details(arr, w_date)
          end
        end
      end

      def self.get_bills w_date, pr, page_no = 0
        doc = {
          version: '1.0',
          merchant_id: pr.basic_info[:channel_mch_id],
          agent_merchant_id: PayRoute::Ddy::AgentMerchantId,
          merchant_trans_id: SecureRandom.hex(12),
        }
        content = {
          body: {
            trans_date: w_date.strftime('%Y%m%d'),
            business_type: '1',
            bill_type: '1',
            page_no: (page_no * 100),
            page_size: 100,
          }
        }
        doc[:business_content] = content
        url = PayRoute::Ddy::Url + '/api/bill'
        doc = pr.sign!(doc)
        resp = HTTParty.post(url, body: doc.to_json, verify: false, headers: { 'Content-Type' => 'application/json' })
        content = pr.format_resp(resp.body)
        if content[:business_code] == 'E_0000' && content[:business_status] == '1'
          content
        else
          Debug.log(title: 'ddy_bill_download_err', doc: doc, resp: content)
          {}
        end
      end

      DETAIL_DICT = {
        cusid:               '商户号',
        _1:                  '序号',
        business_type:       '业务类型',
        pay_order_id:        '批次号/交易订单号',
        out_trade_id:        '平台流水号',
        org_id:              '退款原交易订单号',
        org_out_id:          '退款原交易平台流水号',
        _4:                  '币种',
        total_fee:           '交易金额',
        trade_fee:           '手续费',
        trade_state:         '结算状态',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.split('|').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            next if k.to_s.start_with?('_')
            v = fv.presence&.strip
            if k =~ /_fee$/i && v
              v = v.to_s.to_cent
            end
            h[k] = v
          end
          next unless h[:pay_order_id]
          # 大都云的账单只有成功的，通道不带退款功能
          h[:trade_state] = 0 # 支付成功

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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Ddy)
        end
        # pbs_arr.each { |ub| ub.make_summary }
      end

    end
  end
end
