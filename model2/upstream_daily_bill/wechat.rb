# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class UpstreamDailyBill
    class Wechat < self
      # 总交易单数，总交易额，总退款金额，总代金券或立减优惠退款金额，手续费总金额
      #   field :order_count, type: Integer #总交易单数
      #   field :total_fee, type: Integer #总交易额
      #   field :total_refund_fee, type: Integer #总退款金额
      #   field :total_coupon_fee, type: Integer #总企业红包退款金额
      #   field :total_trade_fee, type: Integer #手续费总金额

      CONF = {
        appid: 'wx26a0ffd6bfa99df7',
        mch_id: '1322054701',
        key: '6Uc2ACa4EpRuZe86fetUsPEcuspUWUcr',
        url: 'https://api.mch.weixin.qq.com/pay/downloadbill',
        fname: '/js/websites/data/wechat_bills/%s.csv'
      }
      # 接口文档：https://pay.weixin.qq.com/wiki/doc/api/jsapi_sl.php?chapter=9_6
      def self.download(w_date = Date.yesterday)
        fn = format(CONF[:fname], w_date)
        unless File.exists?(fn)
          doc = {
            appid:     CONF[:appid],
            mch_id:    CONF[:mch_id],
            bill_date: w_date.to_ymd_str,
            bill_type: 'ALL'
          }
          sign!(doc, CONF[:key]) # 微信支付服务商的密钥，我们提供
          content = HTTParty.post(CONF[:url], body: doc.to_simple_xml).body
          File.write(fn, content)
        end
        arr = (content || File.read(fn)).split("\r\n")
        make_details(arr[1..-3], w_date)
        # wirte_pooul_bill(w_date)
      end

      def self.sign!(doc, key)
        doc[:nonce_str] = nonce_str
        doc[:sign] = digest_md5(doc.to_signing_str + "&key=#{key}")
        doc
      end

      # def self.pull(w_date = Date.yesterday)
      #   download(w_date)
      #   PooulDailyBillSummary::Wechat.make_bills(w_date)
      # end

      DETAIL_DICT = {
        trade_at:          '交易时间',
        appid:             '公众账号ID',
        mch_id:            '商户号',
        sub_mch_id:        '子商户号',
        device_info:       '设备号',
        out_trade_id:      '微信订单号',
        pay_order_id:      '商户订单号',
        openid:            '用户标识',
        trade_type:        '交易类型',
        trade_state:       '交易状态',
        bank_type:         '付款银行',
        fee_type:          '货币种类',
        total_fee:         '总金额',
        coupon_fee:        '代金券金额',
        refund_id:         '微信退款单号',
        refund_order_id:   '商户退款单号',
        refund_fee:        '退款金额',
        coupon_refund_fee: '充值券退款金额',
        refund_channel:    '退款类型',
        refund_status:     '退款状态',
        body:              '商品名称',
        attach:            '商户数据包',
        trade_fee:         '手续费',
        trade_rate:        '费率',
        order_fee:         '订单金额',
        refund_fee_apply:  '申请退款金额',
        rate_remark:       '费率备注'
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.chomp.from(1).split(',`').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            v = fv.presence
            if k =~ /_fee$/i && v
              v = v.to_cent
            end
            h[k] = v
          end
          # h.compact!

          # Success|Refund|Revoked
          self.Constget(h[:trade_state].downcase).create h + {w_date: w_date}
        end
      end

      def self.wirte_pooul_bill(w_date)
        # pbs_arr = Set[]
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          bill_info = ub.except(%i[_id _type])

          if ub[:trade_state] == 'SUCCESS'
            bill_info.delete_if { |k, _v| k =~ /refund/i }
          end

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          # pbs_arr << pbs
          #
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Wechat)
        end
        # pbs_arr.each { |ub| ub.make_summary }
      end
    end

  end
end
