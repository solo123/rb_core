# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Jl < self

      def self.download(w_date = Date.yesterday)
        pr_ids = PayOrder::Jl.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)

        PayRoute.in(id: pr_ids).each do |pr|
          url = "http://agentbill.jlpay.com/accountFile/download/#{pr[:sp_mch_id]}/#{w_date.strftime('%Y%m%d')}"
          doc = {
            agentId: pr[:sp_mch_id],
            date: w_date.strftime('%Y%m%d'),
          }
          str = doc.stringify_keys.sort.to_h.to_json
          private_key = OpenSSL::PKey::RSA.new(pr[:channel_key])
          doc[:sign] = Base64.strict_encode64(private_key.sign('sha256', str))

          url = url + '?sign_data=' + CGI.escape(doc[:sign])

          resp = HTTParty.get(url, headers: { 'Content-Type' => 'application/json' })
          if resp.code == 200
            df = pr[:sp_mch_id] + '_' + w_date.strftime('%Y%m%d') + '.zip'
            zip_dir = '/js/websites/data/jl_bills'
            csv_dir = '/js/websites/data/jl_bills/jl_csv'
            zip_fn = "#{zip_dir}/#{df}"
            Dir.mkdir(zip_dir, 0777) unless Dir.exists?(zip_dir)
            File.write(zip_fn, resp.body) unless File.exists?(zip_fn)
            Archive::Zip.extract(zip_fn, csv_dir)
            if Dir.exists?(csv_dir + '/v1.0')
              Dir.each_child(csv_dir + '/v1.0') do |fn|
                if fn['_1_24']
                  arr = []
                  File.read("#{csv_dir + '/v1.0'}/#{fn}").split("\r\n").each do |r|
                    arr << r if r[0] == pr[:channel_mch_id]
                  end
                  make_details(arr, w_date) if arr.length > 0
                end
              end
            else
              Dir.each_child(csv_dir) do |fn|
                if fn['_1_24']
                  arr = []
                  File.read("#{csv_dir}/#{fn}").split("\n").each do |r|
                    arr << r if r.start_with?(pr[:channel_mch_id])
                  end
                  # puts arr
                  make_details(arr, w_date) if arr.length > 0
                end
              end
            end
            FileUtils.rm_rf csv_dir
          else
            Debug.log title: 'jl_bill_download_err', url: url, resp_code: resp.code
          end
        end
      end

# 支付 849584073920410|56767676|1537|30|134727****3344|4|0|||231640686422|134727550517533344|00|20210923164056|20210923|1|||411045783727775491686422||614c3d9801c9115377c949c7||||0
# 退款 849584073920410||1538|30||6|0|||231656380870||00|20210923165631|20210923|1|||411045784512404786380870|411045783815668783513624|614c413f01c911370a02d982||||0
      DETAIL_DICT = {
        channel_mch_id:  '嘉联商户号',
        _1:              '终端号',
        business_type:   '交易类型',
        _2:              '支付类型',
        card_no:         '交易卡号',
        total_fee:       '交易金额',
        trade_fee:       '手续费',
        _3:              '批次号',
        _4:              '流水号',
        _5:              '系统参考号',
        _6:              '授权码',
        _7:              '应答码',
        trade_at:        '交易时间',
        settle_date:     '清算日期',
        _8:              '手续费封顶标记',
        _9:              '渠道手续费',
        _10:             '附加手续费',
        out_trade_id:    '交易订单号',
        ori_trade_id:    '原交易订单号',
        pay_order_id:    '客户订单号',
        _11:             '非标价格商户',
        _12:             '免密免签标志',
        _13:             '渠道金额',
        _14:             '处理方式',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}
          line.split('|').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            next if k.to_s.start_with?('_')
            v = fv.presence&.strip
            if k =~ /fee$/i && v
              v = v.to_i
            end
            h[k] = v
          end

          if h[:ori_trade_id].present?
            h[:trade_state] = 1 # 转入退款
            ro = RefundOrder.where(_id: h[:pay_order_id]).first
            h[:refund_order_id] = ro&._id
            h[:pay_order_id] = ro&.pay_order_id
            h[:trade_at] = h[:trade_at][0, 8] + ' ' + h[:trade_at][8, 6]
          else
            h[:trade_state] = 0 # 支付成功
            h[:trade_at] = h[:trade_at][0, 8] + ' ' + h[:trade_at][8, 6]
          end

          if h[:refund_order_id]
            fee = h.delete(:total_fee)
            h[:refund_fee] = fee
          end

          doc = h + { w_date: w_date }
          self.Constget(h[:refund_order_id] ? 'refund' : 'success').create! doc
        end
      end

      def self.wirte_pooul_bill(w_date)
        # pbs_arr = Set[]
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          bill_info = ub.except(%i[_id _type])

          # if ub[:trade_state] == 'SUCCESS'
          #   bill_info.delete_if { |k, _v| k =~ /refund/i }
          # end

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:channel_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          # pbs_arr << pbs
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Jl)
        end
        # pbs_arr.each { |ub| ub.make_summary }
      end
    end

  end
end
