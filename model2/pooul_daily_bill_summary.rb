# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PooulDailyBillSummary
    include Mongoid::MyDbTools

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:PooulDailyBillSummary) }
    field :summary, type: Hash, default: {}
    field :w_date, type: Date
    field :sub_mch_id, type: String

    has_many :pooul_daily_bill_details
    belongs_to :merchant, index: true, inverse_of: nil

    index({merchant_id: 1, w_date: -1, sub_mch_id: 1}, unique: true)
    index({level_code: 1, w_date: -1})
    index w_date: -1

    before_create do |s|
      s[:level_code] = s.merchant.level_code
    end

    ZIP_DIR = '/js/websites/data/zip_bill_downloads/'

    def self.make_bills(w_date = Date.yesterday)
      of_date(w_date).ne(sub_mch_id: 'cmbc_fund').each { |pbs| pbs.make_summary }
      make_tenant_zip_bill(w_date)
      make_platform_zip_bill(w_date)
    end

    def make_summary
      s = pooul_daily_bill_details.each_with_object(Hash.default_hash_0) do |d, h|
        lk = h[d[:pay_type]&.tr('.', '_') || 'nil']
        tt = h[:total]

        lk[:total_fee] += d[:total_fee]
        tt[:total_fee] += d[:total_fee]

        lk[:order_count] += 1
        tt[:order_count] += 1

        #tenant
        lk[:total_trade_fee] = lk[:total_trade_fee].to_i + d[:trade_fee]
        tt[:total_trade_fee] = tt[:total_trade_fee].to_i + d[:trade_fee]

        lk[:total_settle_fee] = lk[:total_settle_fee].to_i + d[:settle_fee]
        tt[:total_settle_fee] = tt[:total_settle_fee].to_i + d[:settle_fee]

        lk[:total_refund_fee] = lk[:total_refund_fee].to_i + d[:refund_fee]
        tt[:total_refund_fee] = tt[:total_refund_fee].to_i + d[:refund_fee]

        lk[:amount_settle_fee] = lk[:amount_settle_fee].to_i + d[:settle_fee] - d[:refund_fee]
        tt[:amount_settle_fee] = tt[:amount_settle_fee].to_i + d[:settle_fee] - d[:refund_fee]
      end
      # ap ['s', s]
      set summary: s
    end

    # 生成的文件名格式为：merchant_id + channel_mch_id + day（month）+ details（summary）
    # 明细文件：5399355381712172-1503466851-20180630-details.csv
    # 汇总文件：5399355381712172-1503466851-20180630-summary.csv
    # 压缩文件：5399355381712172-20180630.gzip

    SUMMARY_HEADERS = {
      pay_type:          '支付类型',
      order_count:       '交易笔数',
      total_fee:         '支付总金额',
      total_trade_fee:   '手续费总金额',
      total_settle_fee:  '应结算总金额',
      total_refund_fee:  '退款总金额',
      amount_settle_fee: '实际结算金额'
    }

    SUMMARY_FN = '/js/websites/data/tmp_csv/%s-%s-summary.csv'

    def self.make_tenant_zip_bill(w_date = Date.yesterday)
      file_names = Hash.default_arr
      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) } }

      self.of_date(w_date).each do |pbs|
        # next unless pbs.merchant?
        file_names[pbs[:merchant_id]] << pbs.make_order_detail_csv unless pbs[:sub_mch_id] == 'cmbc_fund'
        pbs.summary.each { |k, v| v.each { |k2, v2| s[pbs[:merchant_id]][k.tr('_', '.')][k2] += v2 } }
      end

      pay_type_desc = PayOrder::PAY_TYPE_DESC.merge({ 'cmbc.fund' => '网银转账' })

      s.each do |mid, d|
        fn_s = SUMMARY_FN % [mid, w_date.to_ymd_str]
        FileUtils.rm_rf(fn_s) if File.exist?(fn_s)
        CSV.create_with_bom(fn_s, headers: SUMMARY_HEADERS.values) do |csv|
        # CSV.open(fn_s, 'wb:gbk') do |csv|
        #   csv << SUMMARY_HEADERS.values
          d.except('total').each do |k, v|
            csv << [pay_type_desc[k.tr('_', '.')], *SUMMARY_HEADERS.keys.from(1).map { |k2| _cent_to_yuan(k2, v[k2.to_s]) }]
          end

          csv << ['总计', *SUMMARY_HEADERS.keys.from(1).map { |k| _cent_to_yuan(k, d['total'][k.to_s]) }]
        end
        file_names[mid] << fn_s
      end

      CmbcFund.make_fund_detail_csv(w_date).each { |mid, fn_arr| file_names[mid].concat fn_arr }

      file_names.each do |mid, fn_arr|
        zip_fn = "#{mid}-#{w_date.to_ymd_str}.zip"
        target = ZIP_DIR + zip_fn
        FileUtils.rm_rf(target) if File.exist?(target)
        Archive::Zip.archive(target, fn_arr) #todo: file name hash to sub-dirs
      end

    end

    DETAIL_HEADERS = {
      created_at:        '创建时间',
      trade_at:          '付款完成时间',
      tally_date:        '记账日期',
      merchant_id:       '商户编号',
      partner_mch_id:    '自定义商户编号',
      short_name:        '商户简称',
      pay_order_id:      '平台订单号',
      mch_trade_id:      '商户订单号',
      out_trade_id:      '支付渠道单号',
      pay_type:          '支付类型',
      trade_state:       '支付状态',
      total_fee:         '支付金额',
      settle_rate:        '手续费率',
      trade_fee:         '手续费金额',
      coupon_fee:        '代金券金额',
      settle_fee:        '应结算金额',
      refund_order_id:   '退款单号',
      refund_fee:        '退款金额',
      coupon_refund_fee: '代金券退款金额',
      refund_status:     '退款状态',
      appid:             'appid',
      openid:            '付款人信息',
      body:              '商品描述',
      attach:            '附加信息',
      device_info:       '设备编号',
      op_user_id:        '操作员',
      bank_type:         '付款渠道',
      fee_type:          '币种'
    }

    DETAILS_FN = '/js/websites/data/tmp_csv/%s-%s-%s-order-detail.csv'

    def make_order_detail_csv
      m = Merchant.find(self[:merchant_id])
      bank_types = YAML.load_file('config/bank_type.yml')
      fn_d = DETAILS_FN % [self[:merchant_id], sub_mch_id, w_date.to_ymd_str]
      FileUtils.rm_rf(fn_d) if File.exist?(fn_d)
      # 20200102 add 配置中需要导出的字段
      headers = DETAIL_HEADERS.values
      extends = MerchantConfig.where(merchant_id: m[:platform_merchant_id]).first.try(:extends).to_a
      headers = headers + extends.map{ |e| e[:cn_name] } if extends.count > 0
      # 20201019 add 添加导出title前要将商户字眼全部换掉
      if m.platform_merchant? || m.tenant_merchant?
        pm = m.platform_merchant? ? m : m.platform_merchant
        it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
        headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
      end
      CSV.create_with_bom(fn_d, headers: headers) do |csv|
      # CSV.open(fn_d, 'wb:gbk') do |csv|
      #   csv << DETAIL_HEADERS.values
        pooul_daily_bill_details.each do |d|
          data = DETAIL_HEADERS.keys.map do |k|
            if k == :partner_mch_id
              v = "#{ m.try(:partner_mch_id) }"
            elsif k == :short_name
              v = "#{ m.business[:short_name] }"
            else
              v = _cent_to_yuan(k, d.try(k))
            end
            # 这几个字段会被科学计数法干扰
            v = '`' + v if k.in?([:merchant_id, :partner_mch_id, :mch_trade_id, :out_trade_id])
            # 获取限制付款人真实姓名
            v = TradeOrder.where(biz_id: d.try(:pay_order_id)).first.try(:user_info) if k == :openid
            # 要替换成中文
            v = PayOrder::PAY_TYPE_DESC[v] if k == :pay_type
            v = Response::TRADE_DESC[v.to_i] if k == :trade_state
            v = bank_types[v].present? ? bank_types[v] : v if k == :bank_type

            v
          end
          # 20200102 add 配置中需要导出的字段
          if extends.count > 0
            extends.map{ |e| e[:en_name] }.each do |en_name|
              j = d.dig(:extend_data, en_name.to_sym)
              data << (/^[0-9]*$/.match(j).to_s.length > 0 ? ('`' + j) : j)
            end
          end
          csv << data
        end
      end
      fn_d
    end

    # -----platform

    PLATFORM_SUMMARY_HEADERS = {
      pay_type:          '支付类型',
      order_count:       '交易笔数',
      total_fee:         '支付总金额',
      total_trade_fee:   '手续费总金额',
      total_settle_fee:  '应结算总金额',
      total_refund_fee:  '退款总金额',
      amount_settle_fee: '实际结算金额'
    }
    def self.make_platform_zip_bill(w_date = Date.yesterday)
      file_names = Hash.default_arr
      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) } }

      self.of_date(w_date).ne(platform_merchant_id: nil).each do |pbs|
        # next unless pbs.merchant?
        # file_names[pbs[:platform_merchant_id]] << pbs.make_platform_order_detail_csv unless pbs[:sub_mch_id] == 'cmbc_fund'
        pbs.summary.each { |k, v| v.each { |k2, v2| s[pbs[:platform_merchant_id]][k.tr('_', '.')][k2] += v2 } }
      end

      pay_type_desc = PayOrder::PAY_TYPE_DESC.merge({ 'cmbc.fund' => '网银转账' })

      s.each do |mid, d|
        fn_s = SUMMARY_FN % [mid, w_date.to_ymd_str]
        FileUtils.rm_rf(fn_s) if File.exist?(fn_s)
        CSV.create_with_bom(fn_s, headers: PLATFORM_SUMMARY_HEADERS.values) do |csv|
        # CSV.open(fn_s, 'wb:gbk') do |csv|
        #   csv << PLATFORM_SUMMARY_HEADERS.values
          d.except('total').each do |k, v|
            csv << [pay_type_desc[k.tr('_', '.')], *PLATFORM_SUMMARY_HEADERS.keys.from(1).map { |k2| _cent_to_yuan(k2, v[k2.to_s]) }]
          end

          csv << ['总计', *PLATFORM_SUMMARY_HEADERS.keys.from(1).map { |k| _cent_to_yuan(k, d['total'][k.to_s]) }]
        end
        file_names[mid] << fn_s
      end

      make_platform_order_detail_csv(w_date).each { |mid, fn_arr| file_names[mid].concat fn_arr }
      CmbcFund.make_platform_fund_detail_csv(w_date).each { |mid, fn_arr| file_names[mid].concat fn_arr }

      file_names.each do |mid, fn_arr|
        zip_fn = "#{mid}-#{w_date.to_ymd_str}.zip"
        target = ZIP_DIR + zip_fn
        FileUtils.rm_rf(target) if File.exist?(target)
        Archive::Zip.archive(target, fn_arr) #todo: file name hash to sub-dirs
      end
    end

    PLATFORM_DETAIL_HEADERS = {
      created_at:        '创建时间',
      trade_at:          '付款完成时间',
      tally_date:        '记账日期',
      merchant_id:       '商户编号',
      partner_mch_id:    '自定义商户编号',
      short_name:        '商户简称',
      pay_order_id:      '平台订单号',
      mch_trade_id:      '商户订单号',
      out_trade_id:      '支付渠道单号',
      pay_type:          '支付类型',
      trade_state:       '支付状态',
      total_fee:         '支付金额',
      settle_rate:        '手续费率',
      trade_fee:         '手续费金额',
      coupon_fee:        '代金券金额',
      settle_fee:        '应结算金额',
      refund_order_id:   '退款单号',
      refund_fee:        '退款金额',
      coupon_refund_fee: '代金券退款金额',
      refund_status:     '退款状态',
      appid:             'appid',
      openid:            '付款人信息',
      body:              '商品描述',
      attach:            '附加信息',
      device_info:       '设备编号',
      op_user_id:        '操作员',
      bank_type:         '付款渠道',
      fee_type:          '币种'
    }

    def self.make_platform_order_detail_csv(w_date)
      bank_types = YAML.load_file('config/bank_type.yml')
      file_names = Hash.default_arr
      doc_set =  Hash.new { |h, k| h[k] = Hash.default_arr }

      PooulDailyBillDetail.of_date(w_date).each do |d|
        next unless d[:platform_merchant_id]
        doc_set[d[:platform_merchant_id]][d[:sub_mch_id]] << d
      end

      doc_set.each do |platform_merchant_id, v|
        # 20200102 add 配置中需要导出的字段
        headers = PLATFORM_DETAIL_HEADERS.values
        extends = MerchantConfig.where(merchant_id: platform_merchant_id).first.try(:extends).to_a
        headers = headers + extends.map{ |e| e[:cn_name] } if extends.count > 0
        # 20201019 add 添加导出title前要将商户字眼全部换掉
        pm = Merchant.find(platform_merchant_id)
        it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
        headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
        v.each do |sub_mch_id, ds|
          fn_d = DETAILS_FN % [platform_merchant_id, sub_mch_id, w_date.to_ymd_str]
          file_names[platform_merchant_id] << fn_d

          FileUtils.rm_rf(fn_d) if File.exist?(fn_d)
          CSV.create_with_bom(fn_d, headers: headers) do |csv|
          # CSV.open(fn_d, 'wb:gbk') do |csv|
          #   csv << PLATFORM_DETAIL_HEADERS.values
            ds.each do |d|
              m = Merchant.find(d.merchant_id)
              data = PLATFORM_DETAIL_HEADERS.keys.map do |k|
                if k == :partner_mch_id
                  v = "#{ m.try(:partner_mch_id) }"
                elsif k == :short_name
                  v = "#{ m.business[:short_name] }"
                else
                  v = _cent_to_yuan(k, d.try(k))
                end
                # 这几个字段会被科学计数法干扰
                v = '`' + v if k.in?([:merchant_id, :partner_mch_id, :mch_trade_id, :out_trade_id])
                # 获取限制付款人真实姓名
                v = TradeOrder.where(biz_id: d.try(:pay_order_id)).first.try(:user_info) if k == :openid
                # 要替换成中文
                v = PayOrder::PAY_TYPE_DESC[v] if k == :pay_type
                v = Response::TRADE_DESC[v.to_i] if k == :trade_state
                v = bank_types[v].present? ? bank_types[v] : v if k == :bank_type

                v
              end
              # 20200102 add 配置中需要导出的字段
              if extends.count > 0
                extends.map{ |e| e[:en_name] }.each do |en_name|
                  j = d.dig(:extend_data, en_name.to_sym)
                  data << (/^[0-9]*$/.match(j).to_s.length > 0 ? ('`' + j) : j)
                end
              end
              csv << data
            end
          end
        end
      end

      file_names
    end
  end
end
