# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class UpstreamDailyBill
    class Ccb < self
      
      CONF = {
        # appid: 'wx26a0ffd6bfa99df7',
        # mch_id: '1322054701',
        # key: '6Uc2ACa4EpRuZe86fetUsPEcuspUWUcr',
        url: 'http://120.77.246.215:9091',
        # fname: '/js/websites/data/ccb_bills/%s_%s.csv'
      }
      CCB_DUIZHANG_XML = <<~EOH
        <?xml version="1.0" encoding="GB2312" standalone="yes"?>
        <TX>
          <REQUEST_SN>%{request_sn}</REQUEST_SN>
          <CUST_ID>105000753994555</CUST_ID>
          <USER_ID>poo</USER_ID>
          <PASSWORD>caiYou18</PASSWORD>
          <TX_CODE>%{tx_code}</TX_CODE>
          <LANGUAGE>CN</LANGUAGE>
          <TX_INFO>
            <DATE>%{date}</DATE>
            <KIND>1</KIND>
            <FILETYPE>1</FILETYPE>
            <TYPE>%{type}</TYPE>
            <NORDERBY>2</NORDERBY>
            <POS_CODE></POS_CODE>
            <STATUS>3</STATUS>
            <BILL_FLAG>1</BILL_FLAG>
            <Mrch_No>%{mch_id}</Mrch_No>
          </TX_INFO>
        </TX>
      EOH
      CCB_DOWNLOAD_XML = <<~EOH
        <?xml version="1.0" encoding="GB2312" standalone="yes"?>
        <TX>
          <REQUEST_SN>%{request_sn}</REQUEST_SN>
          <CUST_ID>105000753994555</CUST_ID>
          <USER_ID>poo</USER_ID>
          <PASSWORD>caiYou18</PASSWORD>
          <TX_CODE>%{tx_code}</TX_CODE>
          <LANGUAGE>CN</LANGUAGE>
          <TX_INFO>
            <SOURCE>%{df}</SOURCE>
            <FILEPATH>merchant/shls</FILEPATH>
            <LOCAL_REMOTE>0</LOCAL_REMOTE>
          </TX_INFO>
        </TX>
      EOH
      def self.download(w_date = Date.yesterday)
        pr_ids = PayOrder::Ccb.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
        mch_ids = PayRoute.in(id: pr_ids).distinct(:channel_mch_id)

        mch_ids.each do |mch_id|

          duizhang_doc = {
            request_sn:     rand(1000000000000000..9999999999999999),
            tx_code:        '5W1005',
            date:           w_date.strftime('%Y%m%d'),
            type:           '0',
            mch_id:         mch_id
          }

          duizhang_xml = format(CCB_DUIZHANG_XML, duizhang_doc)
          resp = HTTParty.post CONF[:url], body: { requestXml: duizhang_xml }, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
          t = Hash.from_xml resp.body
          
          unless t['TX']['RETURN_CODE'] == '000000'
            Debug.log title: 'ccb_bill_step1_download_err', t: t
            next
          end
          df = t['TX']['TX_INFO']['FILE_NAME']

          zip_dir = '/tmp/t1'
          csv_dir = '/tmp/t2'
          zip_fn = "#{zip_dir}/#{df}"

          download_doc = {
            request_sn: rand(1000000000000000..9999999999999999),
            tx_code: '6W0111',
            df: df
          }
          download_xml = format(CCB_DOWNLOAD_XML, download_doc)
          d_resp = HTTParty.post CONF[:url], body: { requestXml: download_xml }, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
          d_t = Hash.from_xml d_resp.body

          unless d_t['TX']['RETURN_CODE'] == '000000'
            Debug.log title: 'ccb_bill_step2_download_err', t: d_t
            next
          end
          down_link = 'http://ccbftp.pooul.com:9527/' + df

          File.write(zip_fn, HTTParty.get(down_link).body) unless File.exists?(zip_fn)

          Archive::Zip.extract(zip_fn, csv_dir)
          Dir.each_child(csv_dir) do |fn|
            next if File.extname(fn) == '.xlsx'
            arr = File.read("#{csv_dir}/#{fn}").split("\n")[2..-1]
            make_details(arr, w_date)
          end
          FileUtils.rm_rf csv_dir
          FileUtils.rm_rf zip_fn
        end
        # wirte_pooul_bill(w_date)
      end

      # def self.pull(w_date = Date.yesterday)
      #   download(w_date)
      #   PooulDailyBillSummary::Alipay.make_bills(w_date)
      # end

      DETAIL_DICT = {
        trade_at:        '交易时间',
        tally_date:      '记账日期',
        out_trade_id:    '银行流水号',
        refund_order_id: '商户流水号',
        pay_order_id:    '订单号',
        trade_state:     '订单状态',
        _1:              '付款方账号/客户号',
        _2:              '付款方户名',
        fee:             '订单金额',
        total_fee:       '交易金额',
        trade_fee:       '手续费',
        settle_fee:      '结算金额',
        _3:              '柜台代码',
        channel_name:    '发卡行/通道',
        _4:              '支付卡种',
        _5:              '交易类型',
        _6:              '期数',
        _7:              '授权号',
        _8:              '项目号',
        _9:              '基本户',
        _10:             '备注一',
        _11:             '备注二',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}
          line.split("\t").each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            next if k.to_s.start_with?('_')
            v = fv.presence&.strip
            if k =~ /fee$/i && v
              v = v.to_cent
            end
            h[k] = v
          end

          if h[:refund_order_id]
            fee = h.delete(:total_fee)
            h[:refund_fee] = fee * -1
          end

          h[:trade_state] = h[:trade_state] == '成功' ? (h[:refund_order_id] ? 1 : 0) : 5

          doc = h + {w_date: w_date}
          self.Constget(h[:refund_order_id] ? 'refund' : 'success').create! doc
        end
      end

      def self.wirte_pooul_bill(w_date)
        # pbs_arr = Set[]
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          bill_info = ub.except(%i[_id _type fee trade_fee settle_fee])

          # if ub[:trade_state] == 'SUCCESS'
          #   bill_info.delete_if { |k, _v| k =~ /refund/i }
          # end

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          # pbs_arr << pbs
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Ccb)
        end
        # pbs_arr.each { |ub| ub.make_summary }
      end

      # 暂时以我们自己的pay_order为准，所以现在用这个方法生成detail
      def self.wirte_bill(w_date)
        from = w_date
        to = w_date.tomorrow
        PayOrder::Ccb.in(trade_state: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Ccb)
        end
        RefundOrder::Ccb.in(refund_status: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |ro|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Ccb)
        end
      end

      # # 下面是修补数据部分，后面要注释掉
      # def self.fix_wirte_pooul_bill_test(w_date)
      #   ids = []
      #   of_date(w_date).includes(:pay_order).each do |ub|
      #     next unless ub.pay_order?
      #     next if PooulDailyBillDetail.where(pay_order_id: ub.pay_order_id.to_s).first
      #     ids << ub._id
      #   end
      #   ids
      # end

      # def self.fix_wirte_pooul_bill(w_date)
      #   # pbs_arr = Set[]
      #   #只会存在一条记录
      #   of_date(w_date).includes(:pay_order).each do |ub|
      #     next unless ub.pay_order?
      #     next if PooulDailyBillDetail.where(pay_order_id: ub.pay_order_id.to_s).first
      #     bill_info = ub.except(%i[_id _type fee trade_fee settle_fee])
      #     po = ub.pay_order
      #     m = po.merchant
      #     order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
      #     pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
      #     pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Ccb)
      #   end
      # end
    end

  end
end
