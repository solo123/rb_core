# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Ztfzout < self

      require 'net/ftp'

      CONF = {
        # platmerid: 'CF2000733932',
        # bill_user: 'CAS2000733932',
        # bill_pwd:  'O3&sjYT%sM@nfy^Hsyr',
        ip:        '115.182.208.135',
        port:      '21',
        fname:     '/js/websites/data/ztfzout_bills/%s.csv',
      }

      def self.download(w_date = Date.yesterday)
        # 20210514 add 改成全部中投一级商户号都要去拿一次对账单
        zt_platmerids = PayRoute::Ztfzout.where({}).distinct(:zt_platmerid)

        zt_platmerids.each do |zt_platmerid|
          next if zt_platmerid.blank?
          pr = PayRoute::Ztfzout.where(zt_platmerid: zt_platmerid).first
          remote_file = "#{ w_date.year }/cas_pay_#{ zt_platmerid }_#{ w_date.strftime('%Y%m%d') }.txt"
          local_file = CONF[:fname] % (pr[:zt_bill_user] + '-' + w_date.strftime('%Y%m%d'))
          arr = []
          # 使用ftp获取对账单
          ftp = Net::FTP.new(CONF[:ip])
          ftp.login(pr[:zt_bill_user], pr[:zt_bill_pwd])
          ftp.get(remote_file, local_file) rescue nil # 如果上游没有文件，要注意处理错误
          ftp.close
          File.open(local_file, "r") do |f|
            i = 1
            f.each_line do |line|
              data = line.split('|')
              # arr << data if data.length == 19 # 15列数据是汇总，19列数据是明细
              arr << data if i > 1
              i += 1
            end
          end

          make_details(arr, w_date) if arr.length > 0
        end
      end

      DETAIL_DICT = {
        trandate:         '交易日期',
        trandatetime:     '交易时间',
        trade_id:         '订单号',
        trancode:         '交易代码',
        paytype:          '支付方式',
        mertrandate:      '客户端交易日期',
        mertrantime:      '客户端交易时间',
        merid:            '中投商户号',
        mername:          '商户名称',
        total_fee:        '交易金额',
        trade_fee:        '手续费',
        profitlist:       '分润结果',
        respcode:         '返回码',
        respmsg:          '返回描述',
        transtatus:       '状态',
        extendfield:      '扩展字段',
        trade_at:         '交易完成时间',
        settle_amt_fee:   '有效结算金额',
        coupon_amt_fee:   '优惠金额',
        _1:               '未知字段1',
        _2:               '未知字段2',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            v = fv
            if k =~ /_fee$/i && v
              v = v.to_s.to_cent
            end
            h[k] = v
          end
          if h[:trancode] == 'CAS016' || h[:trancode] == 'CAS002' || h[:trancode] == 'CAS001'
            h[:trade_state] = 0 # 支付成功
            h[:pay_order_id] = PayOrder.where(self_trade_id: h[:trade_id]).first&._id
          else
            h[:trade_state] = 1 # 转入退款
            ro = RefundOrder.where(self_refund_id: h[:trade_id]).first
            h[:refund_order_id] = ro&._id
            h[:pay_order_id] = ro&.pay_order_id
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
          bill_info = ub.except(%i[_id _type])

          po = ub.pay_order
          m = po.merchant
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:merid], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])

          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Ztfzout)
        end
      end

    end
  end
end
