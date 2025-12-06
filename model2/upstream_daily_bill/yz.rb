# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Yz < self

      CONF = {
        url:   'https://api2.plutuspay.com/open/v2/bill/download',
        # fname: '/js/websites/data/yz_bills/%s.csv',
      }

      def self.download(w_date = Date.yesterday)
        # fn = CONF[:fname] % w_date.strftime('%Y%m%d')

        # arr = []
        # open(fn, "r") do |file|
        #   arr = file.read.split(/\n/)[1..-1]
        # end

        arr = []
        (1..up_request(w_date, 0)).each do |i|
          arr = arr + up_request(w_date, i)
        end

        make_details(arr, w_date)
        # wirte_pooul_bill(w_date)
      end

      def self.up_request w_date, seg
        data = {
          cleanDate: w_date.strftime('%Y-%m-%d'),
          segmentIndex: seg
        }
        encrypt_data = PayRoute::Yz.encrypt(data.to_json)
        sign_data = PayRoute::Yz.sign(Base64.strict_decode64(encrypt_data))
        body = {
          devId: PayRoute::Yz::DEV_ID,
          content: encrypt_data,
          signature: sign_data
        }
        response = HTTParty.post(CONF[:url], body: body.to_json, headers: { 'content-Type' => 'application/json' })
        resp = Json(response.body)
        if PayRoute::Yz.verify(resp[:content], resp[:signature])
          content = Json(PayRoute::Yz.decrypt(resp[:content]))
          if seg == 0
            return content[:SegmentCount]
          else
            return content[:Bills]
          end
        else
          Debug.log(title: 'yz_download_verify_err')
        end
      end

      DETAIL_DICT = {
        ch_trade_id:         '交易号',
        trade_type_id:       '交易类型',
        merchantId:          '平台商户号',
        TerminalID:          '平台终端号',
        ChannelID:           '渠道号',
        mrchnt_code:         '渠道商户号',
        ter_code:            '渠道终端号',
        pay_type_id:         '支付类型',
        total_fee:           '交易金额',
        ReceiveAmount:       '实收金额',
        trade_at:            '支付时间',
        trade_status:        '支付状态',
        trade_fee:           '手续费',
        CaseierPayNO:        '第三方收银号',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.to_a.each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            v = fv[1]
            if k =~ /_fee$/i && v
              v = v.to_s.to_cent
            end
            h[k] = v
          end
          if h[:trade_type_id].to_s == '1'
            h[:trade_state] = 0 # 支付成功
            h[:pay_order_id] = PayOrder.where(ch_trade_id: h[:ch_trade_id]).first&._id
          else
            h[:trade_state] = 1 # 转入退款
            h = h.rename_keys({ ch_trade_id: :ch_refund_id })
            h[:refund_order_id] = RefundOrder.where(ch_refund_id: h[:ch_refund_id]).first&._id
            h[:pay_order_id] = RefundOrder.where(ch_refund_id: h[:ch_refund_id]).first&.pay_order_id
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
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          next if ub.pay_order[:manually_settle] # 如果手动结算，跳过，不生成detail，就不会记到summary中
          bill_info = ub.except(%i[_id _type merchantId TerminalID ChannelID ReceiveAmount CaseierPayNO])

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:mrchnt_code], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])

          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Yz)
        end

      end
    end

  end
end
