# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Zhifu < self

      # # 暂时以我们自己的pay_order为准，所以现在用这个方法生成detail
      # def self.wirte_bill(w_date)
      #   from = w_date
      #   to = w_date.tomorrow
      #   PayOrder::Zhifu.in(trade_state: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
      #     bill_info = {
      #       trade_at: po.created_at,
      #       tally_date: po.created_at.strftime('%F'),
      #       out_trade_id: nil,
      #       trade_state: 0,
      #       pay_order_id: po.id,
      #       total_fee: po.total_fee,
      #       channel_name: nil,
      #       w_date: w_date
      #     }
      #     m = po.merchant
      #     order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
      #     pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
      #     pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zhifu)
      #   end
      #   RefundOrder::Zhifu.in(refund_status: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |ro|
      #     po = ro.pay_order
      #     bill_info = {
      #       trade_at: po.created_at,
      #       tally_date: po.created_at.strftime('%F'),
      #       out_trade_id: nil,
      #       trade_state: 1,
      #       refund_order_id: ro.id,
      #       pay_order_id: po.id,
      #       refund_fee: ro.refund_fee,
      #       channel_name: nil,
      #       w_date: w_date
      #     }
      #     m = po.merchant
      #     order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
      #     pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
      #     pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Zhifu)
      #   end
      # end

      CONF = {
        platid: '604014010000',
        fd: '/js/websites/data/zhifu_bills',
        fn: '/js/websites/data/zhifu_bills/%s.csv',
        url: 'https://query.dinpay.com/queryBill',
      }

      def self.download(w_date = Date.yesterday)
        pr_ids = PayOrder::Zhifu.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
        channel_mch_ids = PayRoute.in(id: pr_ids).pluck(:channel_mch_id).uniq

        channel_mch_ids.each do |channel_mch_id|
          doc = {
            service_type: 'query_bill',
            merchant_code: CONF[:platid],
            sub_merchant_code: channel_mch_id,
            input_charset: 'UTF-8',
            interface_version: 'V1.0',
            bill_data: w_date.strftime('%Y-%m-%d'),
            bill_type: 'ALL',
          }
          doc[:sign] = Base64.strict_encode64(PayRoute::Zhifu::SIGN_PRIVATE.sign('md5', doc.to_signing_str(except: %w[sign sign_type])))
          doc[:sign_type] = 'RSA-S'
          resp = HTTParty.post(CONF[:url], body: doc, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' })
          begin
            r = Json(resp.body)
            # {"retCode":"BILL_FILE_IS_NOT_CREATE","is_success":"F","retMsg":"没有找到账单文件"}
            Debug.log(title: 'zhifu_bill_download_err', r: r)
          rescue
            Dir.mkdir(CONF[:fd], 0777) unless Dir.exists?(CONF[:fd])
            fn = CONF[:fn] % "#{ CONF[:platid] }_#{ w_date.strftime('%Y%m%d') }"
            File.write(fn, resp.body)
            arr = resp.body.split("\n")[1..-3]
            make_details(arr, w_date)
          end
        end
      end

      DETAIL_DICT = {
        trade_at:            '交易时间',
        appid:               '公众号ID',
        platid:              '商家号',
        merid:               '子商户号',
        _1:                  '设备号',
        openid:              '用户标识',
        pay_order_id:        '商家订单号',
        ch_trade_id:         '智付订单号',
        trade_type:          '交易类型',
        status:              '订单状态',
        _2:                  '货币种类',
        total_fee:           '总金额',
        refund_order_id:     '商家退款单号',
        refund_fee:          '退款金额',
        body:                '商品名称',
        trade_fee:           '手续费',
        _3:                  '代金券或立减金额',
        real_fee:            '实收金额',
        settle_fee:          '结算金额',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.chomp.from(1).split(',`').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            v = fv.sub('`', '')
            if k =~ /_fee$/i && v
              v = v.to_s.to_cent
            end
            h[k] = v
          end
          if h[:refund_order_id].blank?
            h[:trade_state] = 0 # 支付成功
          else
            h[:trade_state] = 1 # 转入退款
          end
          # 申请退款，退款处理中不处理，只处理支付成功，已退款
          next unless h[:status].in?(['2', '6'])

          doc = h + { w_date: w_date }
          self.Constget(h[:refund_order_id].blank? ? 'success' : 'refund').create! doc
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
          sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:merid], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          pbs.pooul_daily_bill_details.create!(bill_info + order_info + { trade_fee: ub[:trade_fee] }, PooulDailyBillDetail::Zhifu)
        end
      end

    end
  end
end
