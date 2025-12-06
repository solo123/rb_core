# frozen_string_literal: true

module Ns
  class Url_Cms_BillSummaries < AppBase

    before do
      # login_required!
      pooul_user_only!
    end

    # 平台维度
    post '/search_by_platform' do
      m = Merchant.in(_type: ['Ns::PooulMerchant', 'Ns::PartnerMerchant', 'Ns::PlatformMerchant']).find(params[:merchant_id])
      mids = m.platform_merchant? ? [m.id] : m.descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id)
      if params[:type] == 'day'
        w_dates = (params[:month] + '01').to_date.all_month.map{ |d| d.strftime('%Y-%m-%d') }.uniq
      else
        w_dates = (params[:year] + '0101').to_date.all_year.map{ |d| d.strftime('%Y-%m') }.uniq
      end
      data = BillSummary::Pay.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      summary = Hash.new(0)
      names = PlatformMerchant.in(_id: mids).map { |m| [m.id, m.dig(:business, :short_name)] }.to_h
      mids.each do |mid|
        w_dates.each do |d|
          h[mid][d] = 0
          summary[d] = 0
        end
        h[mid][:total] = 0
        h[mid][:merchant_id] = mid
        h[mid][:name] = names[mid]
      end
      data.each do |s|
        if params[:tab] == 'bijun'
          h[s[:merchant_id]][s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
          h[s[:merchant_id]][:total] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
          summary[s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
        elsif params[:tab] == 'shanghujun'
          h[s[:merchant_id]][s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
          h[s[:merchant_id]][:total] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
          summary[s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
        else
          h[s[:merchant_id]][s[:w_date]] += s[params[:field]].to_i
          h[s[:merchant_id]][:total] += s[params[:field]].to_i
          summary[s[:w_date]] += s[params[:field]].to_i
        end
      end
      halt_ok data: { data: h.values.select{ |v| v[:total] != 0 }, summary: summary }
    end

    # 合作伙伴维度
    post '/search_by_partner' do
      m = Merchant.in(_type: ['Ns::PooulMerchant', 'Ns::PartnerMerchant']).find(params[:merchant_id])
      partners = m.next_level.where(_type: 'Ns::PartnerMerchant').map { |m| [m.level_code, m.dig(:business, :short_name)] }.to_h
      partner_ids = m.next_level.where(_type: 'Ns::PartnerMerchant').map { |m| [m.level_code, m.id] }.to_h
      halt_err :desc_not_have_partner unless partners.length > 0
      mids = m.descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id)
      if params[:type] == 'day'
        w_dates = (params[:month] + '01').to_date.all_month.map{ |d| d.strftime('%Y-%m-%d') }.uniq
      else
        w_dates = (params[:year] + '0101').to_date.all_year.map{ |d| d.strftime('%Y-%m') }.uniq
      end
      data = BillSummary::Pay.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      summary = Hash.new(0)
      p_keys = partners.keys
      key_length = p_keys.first.length
      p_keys.each do |level_code|
        w_dates.each do |d|
          h[level_code][d] = 0
          summary[d] = 0
        end
        h[level_code][:total] = 0
        h[level_code][:merchant_id] = partner_ids[level_code]
        h[level_code][:name] = partners[level_code]
      end
      data.each do |s|
        if s[:level_code][0, key_length].in?(p_keys)
          if params[:tab] == 'bijun'
            h[s[:level_code][0, key_length]][s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
            h[s[:level_code][0, key_length]][:total] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
            summary[s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
          elsif params[:tab] == 'shanghujun'
            h[s[:level_code][0, key_length]][s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
            h[s[:level_code][0, key_length]][:total] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
            summary[s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
          else
            h[s[:level_code][0, key_length]][s[:w_date]] += s[params[:field]].to_i
            h[s[:level_code][0, key_length]][:total] += s[params[:field]].to_i
            summary[s[:w_date]] += s[params[:field]].to_i
          end
        end
      end
      halt_ok data: { data: h.values.select{ |v| v[:total] != 0 }, summary: summary }
    end

    # 平台维度导出
    post '/export_by_platform' do
      m = Merchant.in(_type: ['Ns::PooulMerchant', 'Ns::PartnerMerchant', 'Ns::PlatformMerchant']).find(params[:merchant_id])
      mids = m.platform_merchant? ? [m.id] : m.descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id)
      if params[:type] == 'day'
        w_dates = (params[:month] + '01').to_date.all_month.map{ |d| d.strftime('%Y-%m-%d') }.uniq
      else
        w_dates = (params[:year] + '0101').to_date.all_year.map{ |d| d.strftime('%Y-%m') }.uniq
      end
      data = BillSummary::Pay.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      summary = Hash.new(0)
      names = PlatformMerchant.in(_id: mids).map { |m| [m.id, m.dig(:business, :short_name)] }.to_h
      mids.each do |mid|
        w_dates.each do |d|
          h[mid][d] = 0
          summary[d] = 0
        end
        h[mid][:total] = 0
        h[mid][:merchant_id] = mid
        h[mid][:name] = names[mid]
      end
      data.each do |s|
        if params[:tab] == 'bijun'
          h[s[:merchant_id]][s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
          h[s[:merchant_id]][:total] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
          summary[s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
        elsif params[:tab] == 'shanghujun'
          h[s[:merchant_id]][s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
          h[s[:merchant_id]][:total] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
          summary[s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
        else
          h[s[:merchant_id]][s[:w_date]] += s[params[:field]].to_i
          h[s[:merchant_id]][:total] += s[params[:field]].to_i
          summary[s[:w_date]] += s[params[:field]].to_i
        end
      end

      fn = "exports/bill_summary_platform_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "交易数据平台汇总") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = ['平台商户简称', '平台商户编号']
          w_dates.each{ |d| title_data  << d }
          title_data << '总计'
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          if params[:field] == 'order_count'
            num_style = workbook.styles.add_style({ format_code: '0' })
          else
            num_style = workbook.styles.add_style({ format_code: '0.00' })
          end
          w_dates.each do |k|
            styles << num_style
            types << :float
          end
          styles.unshift(nil).unshift(nil).push(num_style)
          types.unshift(:string).unshift(:string).push(:float)
          # 加入头部汇总
          row = summary.values.unshift('总计').unshift('').push(summary.values.inject(0, :+))
          sheet.add_row row.map{ |r| (r != '总计' && r != '' && params[:field] != 'order_count') ? r.to_yuan : r }, types: types, style: styles
          h.values.select{ |v| v[:total] != 0 }.each do |v|
            row = [v[:name], v[:merchant_id]]
            w_dates.each{ |d| row << (params[:field] == 'order_count' ? v[d] : v[d].to_yuan) }
            row << (params[:field] == 'order_count' ? v[:total] : v[:total].to_yuan)
            sheet.add_row row, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 合作伙伴维度导出
    post '/export_by_partner' do
      m = Merchant.in(_type: ['Ns::PooulMerchant', 'Ns::PartnerMerchant']).find(params[:merchant_id])
      partners = m.next_level.where(_type: 'Ns::PartnerMerchant').map { |m| [m.level_code, m.dig(:business, :short_name)] }.to_h
      partner_ids = m.next_level.where(_type: 'Ns::PartnerMerchant').map { |m| [m.level_code, m.id] }.to_h
      halt_err :desc_not_have_partner unless partners.length > 0
      mids = m.descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id)
      if params[:type] == 'day'
        w_dates = (params[:month] + '01').to_date.all_month.map{ |d| d.strftime('%Y-%m-%d') }.uniq
      else
        w_dates = (params[:year] + '0101').to_date.all_year.map{ |d| d.strftime('%Y-%m') }.uniq
      end
      data = BillSummary::Pay.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      summary = Hash.new(0)
      p_keys = partners.keys
      key_length = p_keys.first.length
      p_keys.each do |level_code|
        w_dates.each do |d|
          h[level_code][d] = 0
          summary[d] = 0
        end
        h[level_code][:total] = 0
        h[level_code][:merchant_id] = partner_ids[level_code]
        h[level_code][:name] = partners[level_code]
      end
      data.each do |s|
        if s[:level_code][0, key_length].in?(p_keys)
          if params[:tab] == 'bijun'
            h[s[:level_code][0, key_length]][s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
            h[s[:level_code][0, key_length]][:total] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
            summary[s[:w_date]] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
          elsif params[:tab] == 'shanghujun'
            h[s[:level_code][0, key_length]][s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
            h[s[:level_code][0, key_length]][:total] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
            summary[s[:w_date]] += s[:merchant_count].to_i > 0 ? (s[:total_fee] / s[:merchant_count]).round(0).to_i : 0
          else
            h[s[:level_code][0, key_length]][s[:w_date]] += s[params[:field]].to_i
            h[s[:level_code][0, key_length]][:total] += s[params[:field]].to_i
            summary[s[:w_date]] += s[params[:field]].to_i
          end
        end
      end

      fn = "exports/bill_summary_partner_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "交易数据合作伙伴汇总") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = ['合作伙伴简称', '合作伙伴编号']
          w_dates.each{ |d| title_data  << d }
          title_data << '总计'
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          if params[:field] == 'order_count'
            num_style = workbook.styles.add_style({ format_code: '0' })
          else
            num_style = workbook.styles.add_style({ format_code: '0.00' })
          end
          w_dates.each do |k|
            styles << num_style
            types << :float
          end
          styles.unshift(nil).unshift(nil).push(num_style)
          types.unshift(:string).unshift(:string).push(:float)
          # 加入头部汇总
          row = summary.values.unshift('总计').unshift('').push(summary.values.inject(0, :+))
          sheet.add_row row.map{ |r| (r != '总计' && r != '' && params[:field] != 'order_count') ? r.to_yuan : r }, types: types, style: styles
          h.values.select{ |v| v[:total] != 0 }.each do |v|
            row = [v[:name], v[:merchant_id]]
            w_dates.each{ |d| row << (params[:field] == 'order_count' ? v[d] : v[d].to_yuan) }
            row << (params[:field] == 'order_count' ? v[:total] : v[:total].to_yuan)
            sheet.add_row row, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 月份交易汇总
    post '/month_summary' do
      m = Merchant.in(_type: ['Ns::PooulMerchant', 'Ns::PartnerMerchant', 'Ns::PlatformMerchant']).find(params[:merchant_id])
      mids = m.platform_merchant? ? [m.id] : m.descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id)
      w_dates = (params[:year] + '0101').to_date.all_year.map{ |d| d.strftime('%Y-%m') }.uniq
      data = BillSummary::Pay.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      data.each do |s|
        h[s[:w_date]][:total_fee] += s[:total_fee].to_i
        h[s[:w_date]][:shoudan] += s[:total_fee].to_i if s[:sub_mch_id] != 'cmbc_fund'
        h[s[:w_date]][:order_count] += s[:order_count].to_i
        h[s[:w_date]][:bijun] += s[:order_count].to_i > 0 ? (s[:total_fee] / s[:order_count]).round(0).to_i : 0
        h[s[:w_date]][:total_trade_fee] += s[:total_trade_fee].to_i
      end
      halt_ok data: h
    end

  end
end
