require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

def make_summary(w_date)
  merchant_counts = Hash.new{ |h, k| h[k] = Hash.new{ |h, k| h[k] = Hash.new{ |h, k| h[k] = [] } } }
  PooulDailyBillSummary.where(w_date: w_date).each do |ps|
    if ps[:sub_mch_id] == 'cmbc_fund'
      t_rng = w_date.all_day
      CmbcFund.where(tran_at: t_rng, merchant_id: ps[:merchant_id]).asc(:id).each do |d|
        # 入驻-日
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'all', value: nil)
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel', value: cf_channel(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'trade_type', value: cf_trade_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'payment_type', value: cf_payment_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'pay_type', value: cf_pay_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_trade_type', value: cf_channel_trade_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_payment_type', value: cf_channel_payment_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_pay_type', value: cf_channel_pay_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        # 入驻-月
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'all', value: nil)
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel', value: cf_channel(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'trade_type', value: cf_trade_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'payment_type', value: cf_payment_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'pay_type', value: cf_pay_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_trade_type', value: cf_channel_trade_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_payment_type', value: cf_channel_payment_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_pay_type', value: cf_channel_pay_type(d))
        inc_fee(bs, d, 'cmbc_fund')
        if ps[:platform_merchant_id].present?
          # 平台-日
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'all', value: nil)
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')]['nil'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')]['nil'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel', value: cf_channel(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'trade_type', value: cf_trade_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_trade_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_trade_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'payment_type', value: cf_payment_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_payment_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_payment_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'pay_type', value: cf_pay_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_pay_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_pay_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_trade_type', value: cf_channel_trade_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel_trade_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel_trade_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_payment_type', value: cf_channel_payment_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel_payment_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel_payment_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_pay_type', value: cf_channel_pay_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel_pay_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][cf_channel_pay_type(d)] << ps[:merchant_id]
          end
          # 平台-月
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'all', value: nil)
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')]['nil'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')]['nil'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel', value: cf_channel(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'trade_type', value: cf_trade_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_trade_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_trade_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'payment_type', value: cf_payment_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_payment_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_payment_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'pay_type', value: cf_pay_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_pay_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_pay_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_trade_type', value: cf_channel_trade_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel_trade_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel_trade_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_payment_type', value: cf_channel_payment_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel_payment_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel_payment_type(d)] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_pay_type', value: cf_channel_pay_type(d))
          inc_fee(bs, d, 'cmbc_fund')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel_pay_type(d)].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][cf_channel_pay_type(d)] << ps[:merchant_id]
          end
        end
      end
    else
      ps.pooul_daily_bill_details.each do |d|
        # 入驻-日
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'all', value: nil)
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel', value: d.short_class_name.downcase)
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'trade_type', value: 'payment')
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'payment_type', value: d.pay_type.split('.')[0])
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'pay_type', value: d.pay_type&.tr('.', '_'))
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_trade_type', value: d.short_class_name.downcase + '_' + 'payment')
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_payment_type', value: d.short_class_name.downcase + '_' + d.pay_type.split('.')[0])
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_pay_type', value: d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_'))
        inc_fee(bs, d, 'pay_order')
        # 入驻-月
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'all', value: nil)
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel', value: d.short_class_name.downcase)
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'trade_type', value: 'payment')
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'payment_type', value: d.pay_type.split('.')[0])
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'pay_type', value: d.pay_type&.tr('.', '_'))
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_trade_type', value: d.short_class_name.downcase + '_' + 'payment')
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_payment_type', value: d.short_class_name.downcase + '_' + d.pay_type.split('.')[0])
        inc_fee(bs, d, 'pay_order')
        bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:merchant_id], search_type: 'channel_pay_type', value: d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_'))
        inc_fee(bs, d, 'pay_order')
        if ps[:platform_merchant_id].present?
          # 平台-日
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'all', value: nil)
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')]['nil'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')]['nil'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel', value: d.short_class_name.downcase)
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.short_class_name.downcase].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.short_class_name.downcase] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'trade_type', value: 'payment')
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')]['payment'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')]['payment'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'payment_type', value: d.pay_type.split('.')[0])
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.pay_type.split('.')[0]].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.pay_type.split('.')[0]] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'pay_type', value: d.pay_type&.tr('.', '_'))
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.pay_type&.tr('.', '_')].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.pay_type&.tr('.', '_')] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_trade_type', value: d.short_class_name.downcase + '_' + 'payment')
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.short_class_name.downcase + '_' + 'payment'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.short_class_name.downcase + '_' + 'payment'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_payment_type', value: d.short_class_name.downcase + '_' + d.pay_type.split('.')[0])
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][value: d.short_class_name.downcase + '_' + d.pay_type.split('.')[0]].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][value: d.short_class_name.downcase + '_' + d.pay_type.split('.')[0]] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%F'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_pay_type', value: d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_'))
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_')].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%F')][d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_')] << ps[:merchant_id]
          end
          # 平台-月
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'all', value: nil)
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')]['nil'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')]['nil'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel', value: d.short_class_name.downcase)
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'trade_type', value: 'payment')
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')]['payment'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')]['payment'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'payment_type', value: d.pay_type.split('.')[0])
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.pay_type.split('.')[0]].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.pay_type.split('.')[0]] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'pay_type', value: d.pay_type&.tr('.', '_'))
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.pay_type&.tr('.', '_')].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.pay_type&.tr('.', '_')] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_trade_type', value: d.short_class_name.downcase + '_' + 'payment')
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase + '_' + 'payment'].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase + '_' + 'payment'] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_payment_type', value: d.short_class_name.downcase + '_' + d.pay_type.split('.')[0])
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase + '_' + d.pay_type.split('.')[0]].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase + '_' + d.pay_type.split('.')[0]] << ps[:merchant_id]
          end
          bs = BillSummary::Pay.find_or_create_by!(w_date: ps.w_date.strftime('%Y-%m'), sub_mch_id: ps[:sub_mch_id], merchant_id: ps[:platform_merchant_id], search_type: 'channel_pay_type', value: d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_'))
          inc_fee(bs, d, 'pay_order')
          unless merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_')].include?(ps[:merchant_id])
            bs.inc(merchant_count: 1)
            merchant_counts[ps[:platform_merchant_id]][ps.w_date.strftime('%Y-%m')][d.short_class_name.downcase + '_' + d.pay_type&.tr('.', '_')] << ps[:merchant_id]
          end
        end
      end
    end
  end
end

def cf_channel d
  d[:channel_type].present? ? d[:channel_type].split('_')[0] : 'minsheng'
end

def cf_trade_type d
  'fund'
end

def cf_payment_type d
  'acc'
end

def cf_pay_type d
  d[:channel_type].present? ? d[:channel_type].split('_')[1] : 'ecp'
end

def cf_channel_trade_type d
  cf_channel(d) + '_' + cf_trade_type(d)
end

def cf_channel_payment_type d
  cf_channel(d) + '_' + cf_payment_type(d)
end

def cf_channel_pay_type d
  cf_channel(d) + '_' + cf_pay_type(d)
end

def inc_fee bs, d, type
  begin
    if type == 'cmbc_fund'
      bs.inc({
        total_fee: d.tran_amount_fee,
        order_count: 1,
        total_trade_fee: 0,
        total_settle_fee: d.tran_amount_fee,
        total_refund_fee: 0,
        amount_settle_fee: d.tran_amount_fee,
      })
    else
      if d[:settle_fee].present?
        trade_fee = d[:trade_fee]
        settle_fee = d[:settle_fee]
        amount_settle_fee = d[:settle_fee] - d[:refund_fee]
      else
        trade_fee = d[:platform_trade_fee]
        settle_fee = d[:platform_settle_fee]
        amount_settle_fee = d[:platform_settle_fee] - d[:refund_fee]
      end
      bs.inc({
        total_fee: d.total_fee,
        order_count: 1,
        total_trade_fee: trade_fee,
        total_settle_fee: settle_fee,
        total_refund_fee: d[:refund_fee],
        amount_settle_fee: amount_settle_fee,
      })
    end
  rescue
    Debug.log_ex($!, title: 'inc_fee_err', detail: d.as_json, type: type)
  end
end

def delete_summary w_date
  # 删除整月
  BillSummary.where(w_date: w_date.strftime('%Y-%m')).destroy_all
  # 删除每日
  w_date.all_month.each do |d|
    BillSummary.where(w_date: d.strftime('%F')).destroy_all
  end
end

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

date = ENV.fetch('w_date', nil) || nil
act = ENV.fetch('act', nil) || nil
if date.present?
  if date.length == 6
    w_date = (date + '01').to_date
  else
    w_date = date&.to_date
  end
else
  w_date = nil
end

if act.present?
  begin
    Debug.log(title: 'delete_new_summary_log_start', w_date: date.to_s)
    if w_date.present?
      delete_summary(w_date)
    end
    Debug.log(title: 'delete_new_summary_log_end', w_date: date.to_s)
  rescue Exception => e
    Debug.log_ex($!, title: 'delete_new_summary_log_error')
  end
else
  begin
    Debug.log(title: 'make_new_summary_log_start', w_date: date.to_s)
    if w_date.present?
      if date.to_s.length == 6
        # 需要处理一个月
        w_date.all_month.each do |d|
          make_summary(d)
        end
      else
        # 只处理一天
        # make_summary(w_date)
      end
    end
    Debug.log(title: 'make_new_summary_log_end', w_date: date.to_s)
  rescue Exception => e
    Debug.log_ex($!, title: 'make_new_summary_log_error')
  end
end

# JASON_ENV="development" ruby make_new_summary.rb
# 00 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby make_new_summary.rb'
# JASON_ENV="production" ruby make_new_summary.rb
# 00 00 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby make_new_summary.rb'
