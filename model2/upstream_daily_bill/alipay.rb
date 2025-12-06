# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class UpstreamDailyBill
    class Alipay < self
      # 账单时间bill_date：日账单格式为yyyy-MM-dd，月账单格式为yyyy-MM。
      #
      # {
      #     alipay_data_dataservice_bill_downloadurl_query_response: {
      #                      code: "10000",
      #                       msg: "Success",
      #         bill_download_url: "http://dwbillcenter.alipay.com/downloadBillFile.resource?
      # bizType=trade&userId=20888129820162050156&fileType=csv.zip&bizDates=20180805&
      # downloadFileName=20888129820162050156_20180805.csv.zip&fileId=%2Ftrade%2F20888129820162050156%2F20180805.csv.zip&timestamp=1533564551&token=95ef5dfd73cd10e454ec98cf81075bad"
      #     },
      #     sign: "foRw+hQL9uF/V1d/BYHORiFKT0nZFzTT9aJJ8h2gKgvrcQdSsDp91KlKF4EpJH/FrzdR6Gbi8QKR6ttcp8s3zMT0OMVBsmfJAzc0ukPe3ByCkQ7Z2jJnSOARspAgo36y5Y9Tb7peFE31xXCc++LVsFZwylNKYAT/GAJzaBLZ7xA="
      # }
      #
      # {
      #                "_id" => 55,
      #           "pay_type" => [
      #         "alipay.scan",
      #         "alipay.micro"
      #     ],
      #              "_type" => "Ns::PayRoute::Alipay",
      #        "merchant_id" => "7609332123096874",
      #     "channel_mch_id" => "2088812982016205",                           #类似于sub_mch_id与channel_key是一一对应。##账号：[20888129820162050156], 其实是阿里的子帐号。userId
      #        "channel_key" => "201807BB809f7612823341ac8a4c9ddbfba97C20",   #@app_auth_token
    #           "sp_appid" => "2016101502183655",                             #支付宝的app_id固定的
      #             "sp_pid" => "2088702700560993",                           #支付宝分润用的ISV_ID
      #         "updated_at" => "2018-07-19T06:43:56.000Z",
      #         "created_at" => "2018-07-19T06:43:56.000Z"
      # }

      CONF = {
        # appid: 'wx26a0ffd6bfa99df7',
        # mch_id: '1322054701',
        # key: '6Uc2ACa4EpRuZe86fetUsPEcuspUWUcr',
        # url: 'https://api.mch.weixin.qq.com/pay/downloadbill',
        fname: '/js/websites/data/alipay_bills/%s_%s.csv'
      }
      def self.download(w_date = Date.yesterday)
        pr_ids = PayOrder::Alipay.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
        ckeys = PayRoute.in(id: pr_ids).distinct(:channel_key)

        ckeys.each do |channel_key|

          doc = {
            app_id:         PayOrder::Alipay::AlipayAppId, #pay_route[:sp_appid],
            method:         'alipay.data.dataservice.bill.downloadurl.query',
            sign_type:      'RSA',
            charset:        'utf-8',
            timestamp:      Time.current.strftime('%F %T'),
            version:        '1.0',
            app_auth_token: channel_key, #pay_route[:channel_key], pay_route[:channel_mch_id]文件名 201807BB809f7612823341ac8a4c9ddbfba97C20
            biz_content:    {bill_type: 'trade', bill_date: w_date.to_s}.to_json #Time.current.strftime('%F')
          }
          begin
            t = Json HTTParty.post(PayOrder::Alipay::TargetUrl, body: AlipaySignTools.sign!(doc)).body
          rescue
            Debug.log_ex($!, title: 'alipay_bill_download_err', channel_key: channel_key)
            next
          end
          sign_ok, resp_doc = AlipaySignTools.verify(t.dup)
          # app_raise :alipay_bill_signature_err unless sign_ok
          # next unless resp_doc[:code] == '10000'

          unless resp_doc[:code] == '10000' && sign_ok
            Debug.log title: 'alipay_bill_download_err', t: t
            next
          end

          down_link = resp_doc[:bill_download_url]
          df = down_link.match(/downloadFileName=([^&]*)&/i)[1]

          zip_dir = '/tmp/t1'
          csv_dir = '/tmp/t2'
          zip_fn = "#{zip_dir}/#{df}"
          Dir.mkdir(zip_dir, 0777) unless Dir.exists?(zip_dir)
          File.write(zip_fn, HTTParty.get(down_link).body) unless File.exists?(zip_fn)
          Archive::Zip.extract(zip_fn, csv_dir)
          Dir.each_child(csv_dir) do |fn|
            next if fn['(']
            # File.write('/tmp/t2/' + fn.encode(Encoding::UTF_8, Encoding::GBK), File.read('/tmp/t1/' + fn).encode(Encoding::UTF_8, Encoding::GBK))
            arr = File.read("#{csv_dir}/#{fn}").encode('UTF-8', 'GBK').split("\r\n")[5..-5]
            make_details(arr, w_date)
          end
          FileUtils.rm_rf csv_dir
        end
        # wirte_pooul_bill(w_date)
      end


      # 支付宝交易号,商户订单号,业务类型,商品名称,创建时间,完成时间,门店编号,门店名称,操作员,终端号,对方账户,订单金额（元）,商家实收（元）,支付宝红包（元）,集分宝（元）,支付宝优惠（元）,商家优惠（元）,券核销金额（元）,券名称,商家红包消费金额（元）,卡消费金额（元）,退款批次号/请求号,服务费（元）,分润（元）,备注

      # def self.pull(w_date = Date.yesterday)
      #   download(w_date)
      #   PooulDailyBillSummary::Alipay.make_bills(w_date)
      # end

      DETAIL_DICT = {
        out_trade_id:  '支付宝交易号',
        pay_order_id:  '商户订单号',
        business_type: '业务类型',
        body:          '商品名称',
        created_at:    '创建时间',
        trade_at:      '完成时间',
        _1:            '门店编号',
        _2:            '门店名称',
        _3:            '操作员',
        device_info:   '终端号',
        openid:        '对方账户',
        # total_fee, refund_fee
        fee:             '订单金额（元)',
        _amount_incurred: '商家实收（元）',
        _4:              '支付宝红包（元）',
        _5:              '集分宝（元）',
        _6:              '支付宝优惠（元）',
        _7:              '商家优惠（元）',
        _8:              '券核销金额（元）',
        _9:              '券名称',
        _10:             '商家红包消费金额（元）',
        _11:             '卡消费金额（元）',
        refund_order_id: '退款批次号/请求号',
        trade_fee:       '服务费（元）',
        _settle_fee:      '分润（元）',
        _12:             '备注',
        # appid:             '空',
        # mch_id:            'pay_orders > merchnat_id',
        # sub_mch_id:        'pay_orders > pay_route_id > channel_mch_id',
        # trade_type:        'pay_orders > pay_type',
        # trade_state:       'pay_orders > trade_state',
        # bank_type:         '空',
        # fee_type:          '空',
        # coupon_fee:        '空',
        # refund_id:         '空',
        # coupon_refund_fee: '空',
        # refund_channel:    '空',
        # refund_status:     '空',
        # attach:            '空',
        # trade_rate:        'pay_orders > settle_rate'
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}
          line.split(',').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            next if k.to_s.start_with?('_')
            v = fv.presence&.strip
            if k =~ /fee$/i && v
              v = v.to_cent
            end
            h[k] = v
          end

          h[:trade_fee] *= -1
          fee = h.delete(:fee)
          if h[:business_type] == '交易'
            h[:total_fee] = fee
          else
            h[:refund_fee] = fee * -1
          end
          # h.compact!

          # Success|Refund|Revoked
          # UpstreamBillDailyDetails.create h + {w_date: w_date}, UpstreamBillDailyDetail::Alipay.Constget(h[:business_type].downcase)
          doc = h + {w_date: w_date}
          self.Constget(h[:business_type] == '交易' ? 'success' : 'refund').create! doc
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
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po[:sub_mch_id], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          # pbs_arr << pbs
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Alipay)
        end
        # pbs_arr.each { |ub| ub.make_summary }
      end
    end

  end
end
