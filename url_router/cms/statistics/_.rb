#frozen_string_literal: true

module Ns
  class Url_Cms_Statistics < AppBase

    before do
      login_required!
    end

    # 输入月份信息可查询平台商户的活跃情况
    get '/platform_merchants_active' do
      m = Merchant.find(params[:merchant_id])
      pms = PlatformMerchant.where(level_code: m.descendant_regexp).pluck(:_id, 'business.short_name').to_h
      dt_rng = (params[:month] + '01').to_date.all_month
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:platform_merchant_id.in => pms.keys, w_date: dt_rng).desc(:w_date).each do |pb|
        pb.summary[:total]&.each do |k, v|
          s[pb.platform_merchant_id][k] += v
        end
      end

      data = []
      s.each do |mid, summary|
        data << {
          merchant_id: mid,
          short_name: pms[mid][:short_name],
          summary: summary
        }
      end
      halt_ok data: data
    end

    # 输入月份信息可查询经销商的活跃情况
    get '/tenant_merchants_active' do
      m = Merchant.find(params[:merchant_id])
      tms = TenantMerchant.where(level_code: m.descendant_regexp).pluck(:_id, 'business.short_name').to_h
      dt_rng = (params[:month] + '01').to_date.all_month
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => tms.keys, w_date: dt_rng).desc(:w_date).each do |pb|
        pb.summary[:total]&.each do |k, v|
          s[pb.merchant_id][k] += v
        end
      end

      data = []
      s.each do |mid, summary|
        data << {
          merchant_id: mid,
          short_name: tms[mid][:short_name],
          summary: summary
        }
      end
      halt_ok data: data
    end

    # 管理人员查看每个月商户数增长量
    get '/year_summary' do
      pooul_user_only!

      parent_m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:year] + '0101').to_date.all_year
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      parent_m.can_use_descendants.where(created_at: dt_rng).each do |m|
        s[m.created_at.strftime('%Y-%m')][:partner_count] += 1 if m._type == 'Ns::PartnerMerchant'
        s[m.created_at.strftime('%Y-%m')][:comm_count] += 1 if m._type == 'Ns::CommMerchant'
        s[m.created_at.strftime('%Y-%m')][:platform_count] += 1 if m._type == 'Ns::PlatformMerchant'
        s[m.created_at.strftime('%Y-%m')][:tenant_count] += 1 if m._type == 'Ns::TenantMerchant'
      end

      halt_ok data: s
    end

    # 输入月份信息可以查询当月所有日期的交易汇总
    get '/month_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:month] + '01').to_date.all_month
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary[:total]&.each do |k, v|
          s[d.w_date.to_s][k] += v
        end
      end

      halt_ok data: s
    end

    # 输入年份信息可以查询当年所有月份的交易汇总
    get '/year_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:year] + '0101').to_date.all_year
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary[:total]&.each do |k, v|
          s[d.w_date.strftime('%Y-%m')][k] += v
        end
      end

      halt_ok data: s
    end

    # 查询下属入驻商户交易数据列表
    get '/sub_merchants_search' do
      m = Merchant.find(params[:merchant_id])
      pms = page_by_created_at(PlatformMerchant.where(level_code: m.descendant_regexp)).all
      dt_rng = params[:start_date].to_date..params[:end_date].to_date
      s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      PooulDailyBillSummary.where(:platform_merchant_id.in => pms.map(&:id), w_date: dt_rng).desc(:w_date).each do |pb|
        pb.summary.each do |k, v|
          v.each do |k2, v2|
            s[pb.platform_merchant_id][k.tr('_', '.')][k2] += v2
          end
        end
      end

      data = []
      pms.each do |pm|
        data << {
          merchant_id: pm.id,
          short_name: pm.dig(:business, :short_name),
          created_at: pm.created_at.to_f,
          summary: s[pm.id]
        }
      end

      halt_ok data: data
    end

    # 了解各平台商户的交易总额
    get '/platform_merchants_desc' do
      m = Merchant.find(params[:merchant_id])
      # pms = PlatformMerchant.where(level_code: m.descendant_regexp).pluck(:_id, 'business.short_name').to_h
      pms = m.can_use_descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id, 'business.short_name').to_h
      dt_rng = params[:start_date].to_date..params[:end_date].to_date
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:platform_merchant_id.in => pms.keys, w_date: dt_rng).desc(:w_date).each do |pb|
        pb.summary[:total]&.each do |k, v|
          s[pb.platform_merchant_id][k.to_sym] += v
        end
      end

      data = []
      s.each do |mid, summary|
        data << {
          merchant_id: mid,
          short_name: pms[mid][:short_name],
          summary: summary
        }
      end

      halt_ok data: data.sort{ |x, y| y[:summary][:total_fee] <=> x[:summary][:total_fee] }[0, 10]
    end

    # 了解各商户使用哪种支付类型占比比较高，月汇总
    get '/pay_type_month_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:month] + '01').to_date.all_month
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s[k.tr('_', '.')][k2] += v2
          end
        end
      end

      halt_ok data: s
    end

    # 了解各商户使用哪种支付类型占比比较高，年汇总
    get '/pay_type_year_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:year] + '0101').to_date.all_year
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s[k.tr('_', '.')][k2] += v2
          end
        end
      end

      halt_ok data: s
    end

    # 了解各商户使用哪种支付类型占比比较高，自定义日期汇总
    get '/pay_type_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = params[:start_date].to_date..params[:end_date].to_date
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s[k.tr('_', '.')][k2] += v2
          end
        end
      end

      halt_ok data: s
    end

    # 了解各商户使用支付渠道时手续费金额占比，月汇总
    get '/pay_channel_month_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:month] + '01').to_date.all_month
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s[k.split('_').first][k2] += v2
          end
        end
      end

      halt_ok data: s
    end

    # 了解各商户使用支付渠道时手续费金额占比，年汇总
    get '/pay_channel_year_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:year] + '0101').to_date.all_year
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s[k.split('_').first][k2] += v2
          end
        end
      end

      halt_ok data: s
    end

    # 了解各商户使用支付渠道时手续费金额占比，自定义日期汇总
    get '/pay_channel_count' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = params[:start_date].to_date..params[:end_date].to_date
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            s[k.split('_').first][k2] += v2
          end
        end
      end

      halt_ok data: s
    end

    # 了解各商户每月/每日的手续费总额占比情况，月汇总
    get '/trade_fee_month_summary' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:month] + '01').to_date.all_month
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary[:total]&.each do |k, v|
          s[d.w_date.to_s][k] += v
        end
      end

      halt_ok data: s
    end

    # 了解各商户每月/每日的手续费总额占比情况，年汇总
    get '/trade_fee_year_summary' do
      m = Merchant.find(params[:merchant_id])
      dt_rng = (params[:year] + '0101').to_date.all_year
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => (m.can_use_descendant_ids << m.id), w_date: dt_rng).desc(:w_date).each do |d|
        d.summary[:total]&.each do |k, v|
          s[d.w_date.strftime('%Y-%m')][k] += v
        end
      end

      halt_ok data: s
    end

    # 了解各分行/支行下的商户交易情况
    get '/partner_business_desc' do
      m = Merchant.find(params[:merchant_id])
      pms = PlatformMerchant.where(level_code: m.descendant_regexp).all
      dt_rng = params[:start_date].to_date..params[:end_date].to_date
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:platform_merchant_id.in => pms.map(&:id), w_date: dt_rng).desc(:w_date).each do |pb|
        pb.summary[:total]&.each do |k, v|
          s[pb.platform_merchant_id][k.to_sym] += v
        end
      end

      partners = pms.map do |pm|
        partner = pm.partner_parent
        [pm.id, partner.dig(:_id), partner.dig(:business, :short_name)]
      end

      data = {}
      s.each do |mid, summary|
        partner = partners.select{ |(x, y, z)| x == mid }.map{ |(x, y, z)| [y, z] }.first
        next unless partner[0]
        data[partner[0]] ||= {
          merchant_id: partner[0],
          partner_business_short_name: partner[1],
        }
        sum = data[partner[0]][:summary].present? ? data[partner[0]][:summary] : Hash.new(0)
        sum[:total_fee] += summary[:total_fee]
        sum[:order_count] += summary[:order_count]
        sum[:total_trade_fee] += summary[:total_trade_fee]
        data[partner[0]][:summary] = sum
      end
      halt_ok data: data.values.sort{ |x, y| y[:summary][:total_fee] <=> x[:summary][:total_fee] }[0, 10]
    end

    # 获取分行下商户数量
    get '/branch_merchants_count' do
      m = Merchant.find(params[:merchant_id])
      pms = PlatformMerchant.where(level_code: m.descendant_regexp).all
      tms = TenantMerchant.where(level_code: m.descendant_regexp).all

      partners = Hash.new { |h, k| h[k] = Hash.new(0) }
      pms.each do |pm|
        partner = pm.partner_parent
        if partner
          partners[partner.id][:merchant_id] = partner.id
          partners[partner.id][:short_name] = partner.dig(:business, :short_name)
          partners[partner.id][:platform_merchant_count] += 1
          partners[partner.id][:tenant_merchant_count] += tms.select{ |tm| tm.platform_merchant_id == pm.id }.count
        end
      end
      halt_ok data: partners.values
    end

    # 查询平台商户交易汇总
    get '/tenant_business_desc' do
      m = Merchant.find(params[:merchant_id])
      tms = TenantMerchant.where(level_code: m.descendant_regexp).pluck(:_id, 'business.short_name').to_h
      dt_rng = params[:start_date].to_date..params[:end_date].to_date
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in => tms.keys, w_date: dt_rng).desc(:w_date).each do |pb|
        pb.summary[:total]&.each do |k, v|
          s[pb.merchant_id][k] += v
        end
      end

      data = []
      s.each do |mid, summary|
        data << {
          merchant_id: mid,
          short_name: tms[mid][:short_name],
          summary: summary
        }
      end

      halt_ok data: data.sort{ |x, y| y[:summary][:total_fee] <=> x[:summary][:total_fee] }[0, 10]
    end

  end
end
