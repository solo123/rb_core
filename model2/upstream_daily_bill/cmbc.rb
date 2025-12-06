# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Cmbc < self

      CONF = {
        url: 'https://epay.cmbc.com.cn/appweb/fileDownload.do',
        file_types: ['WX', 'ZFB'],
        seg_index_start: 0,
        fname: '/js/websites/data/cmbc_bills/%s.csv',
      }

      def self.download(w_date = Date.yesterday)
        pr_ids = PayOrder::Cmbc.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
        origins = {}
        PayRoute.in(id: pr_ids).each do |pr|
          origins[pr.sp_mch_id] = [pr.channel_key_pwd, pr._id]
        end

        origins.each do |sp_mch_id, pr|
          CONF[:file_types].each do |file_type|
            first_resp_doc = fetch(w_date, sp_mch_id, 0, file_type, pr)
            next unless first_resp_doc
            seg_size = Json(first_resp_doc[:body])[:segmentCount].to_i

            seg_contents = []
            (1..seg_size).each do |seg_index|
              resp_doc = fetch(w_date, sp_mch_id, seg_index, file_type, pr)
              seg_contents << Json(resp_doc[:body])[:segmentContent]
            end

            f_data = seg_contents.map{ |c| Base64.decode64(c) }.join.split(/\n/)
            fn = format(CONF[:fname], "#{file_type}_#{w_date}")
            # review: 下面一段处理，是ASCII-8BIT转成UTF-8的时候所使用的方法暂时用着
            CSV.open(fn, "wb") do |csv|
              f_data.each { |d| csv << d.split('|') }
            end
            arr = []
            open(fn, "r:GBK:UTF-8") do |file|
              arr = file.read.split(/\n/)
            end

            make_details(arr, w_date, file_type)
          end
        end
        write_pooul_bill(w_date)
      end

      def self.fetch w_date, sp_mch_id, seg_index, file_type, pr
        data = {
          platformId: sp_mch_id,
          slcTransDate: w_date.strftime('%Y%m%d'),
          segmentIndex: seg_index.to_s,
          fileType: file_type,
          segmentSize: '2',
          reserve: 'reserve'
        }
        doc = sign(pr[0], pr[1], data)
        t = Json(HTTParty.post(CONF[:url], body: doc.to_json, verify: false, headers: { 'content-Type' => 'application/json' }).parsed_response)
        if t[:gateReturnCode].present?
          Debug.log title: 'cmbc_bill_download_err', t: t
          return nil
        end
        Json(decrypt(pr[0], pr[1], t[:businessContext]))
      end

      def self.sign channel_key_pwd, _id, doc
        data = {
          key_pass: channel_key_pwd,
          id: _id.to_s,
          body: doc.to_json
        }
        business_context = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/xiaowei/sign', body: data.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
        {
          businessContext: business_context,
          merchantNo: "",
          merchantSeq: "",
          reserve1: "",
          reserve2: "",
          reserve3: "",
          reserve4: "",
          reserve5: "",
          reserveJson: "",
          securityType: "",
          sessionId: "",
          source: "",
          transCode: "",
          transDate: "",
          transTime: "",
          version: ""
        }
      end

      def self.decrypt channel_key_pwd, _id, context
        data = {
          key_pass: channel_key_pwd,
          id: _id.to_s,
          body: context
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/xiaowei/decrypt', body: data.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      # def self.pull(w_date = Date.yesterday)
      #   download(w_date)
      #   PooulDailyBillSummary::Wechat.make_bills(w_date)
      # end

      DETAIL_DICT = {
        platform_id:       '民生服务商id',
        merchant_no:       '民生商户号',
        merchant_name:     '民生商户名',
        cup_term_id:       '永远固定的AAAAAAAA',
        cup_tsam_no:       '格式为K20180902269811',
        pay_order_id:      '支付订单号',
        _1:                '看着像是民生流水号',
        out_trade_id:      '上游订单号',
        bank_trade_no:     '查详细refNo和bankTradeNo都是这个值',
        trade_type:        '交易类型，正反扫，退货',
        trade_date:        '交易日期',
        trade_time:        '交易时间，不足6位往前补0',
        _2:                '格式为630164251',
        bank_type:         'bank_type',
        total_fee:         '总金额，支付为正，退款为负',
        other_fee:         '不知道什么费用，全是0',
        fee:               '手续费金额，支付为正，退款为负',
        nega_fee:          '手续费金额相反，支付为负，退款为正',
        status_desc:       '全为成功',
        status:            '应该是状态英文表述，但有时没有值',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date, file_type)
        arr.each do |line|
          h = {}

          line.split(',').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            v = fv.presence
            if k =~ /_fee$/i && v
              v = v.to_cent
            end
            h[k] = v
          end
          if h[:status_desc] == '成功' && h[:total_fee] > 0
            h[:trade_state] = 0 # 支付成功
          else
            h[:trade_state] = 1 # 转入退款
            h[:refund_order_id] = RefundOrder.where(ch_refund_id: h[:bank_trade_no]).first&._id
          end

          if h[:refund_order_id]
            h.delete(:bank_type)
            h.delete(:out_trade_id)

            fee = h.delete(:total_fee)
            h[:refund_fee] = fee * -1
          end

          doc = h + {w_date: w_date, file_type: file_type}
          self.Constget(h[:refund_order_id] ? 'refund' : 'success').create! doc
        end
      end

      def self.wirte_pooul_bill(w_date)
        # pbs_arr = Set[]
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          bill_info = ub.except(%i[_id _type _1 _2 bank_trade_no cup_term_id cup_tsam_no fee file_type merchant_name merchant_no nega_fee other_fee status status_desc trade_date trade_time trade_type])

          # if ub[:trade_state] == 'SUCCESS'
          #   bill_info.delete_if { |k, _v| k =~ /refund/i }
          # end

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          # 如果是支付宝，就只有buyer_id，到时候生成对账单的时候，就把buyer_id换成openid
          if order_info[:buyer_id].present?
            order_info[:openid] = order_info[:buyer_id]
          end
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:merchant_no], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])

          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Cmbc)
        end

      end

      # 暂时以我们自己的pay_order为准，所以现在用这个方法生成detail
      def self.wirte_bill(w_date)
        from = w_date
        to = w_date.tomorrow
        PayOrder::Cmbc.in(trade_state: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |po|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Cmbc)
        end
        RefundOrder::Cmbc.in(refund_status: [0, 1]).where(created_at: { '$gte' => from, '$lt' => to }).each do |ro|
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
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Cmbc)
        end
      end

    end
  end
end
