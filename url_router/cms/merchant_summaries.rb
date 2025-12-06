# frozen_string_literal: true

module Ns
  class Url_Cms_MerchantSummaries < AppBase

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
      data = MerchantSummary.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      summary = Hash.new(0)
      names = PlatformMerchant.in(_id: mids).map { |m| [m.id, m.dig(:business, :short_name)] }.to_h
      mids.each do |mid|
        w_dates.each do |d|
          h[mid][d] = 0
          summary[d] = 0
        end
        h[mid][:total] = 0
        h[mid][:name] = names[mid]
      end
      data.each do |s|
        h[s[:merchant_id]][s[:w_date]] += s[params[:field]]
        h[s[:merchant_id]][:total] += s[params[:field]]
        h[s[:merchant_id]][:name] = names[s[:merchant_id]]
        summary[s[:w_date]] += s[params[:field]]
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
      data = MerchantSummary.where(:merchant_id.in => mids, :w_date.in => w_dates).where(@t || {})
      h = Hash.new { |h, k| h[k] = Hash.new(0) }
      summary = Hash.new(0)
      names = PlatformMerchant.in(_id: mids).map { |m| [m.id, m.dig(:business, :short_name)] }.to_h
      mids.each do |mid|
        w_dates.each do |d|
          h[mid][d] = 0
          summary[d] = 0
        end
        h[mid][:total] = 0
        h[mid][:name] = names[mid]
      end
      data.each do |s|
        h[s[:merchant_id]][s[:w_date]] += s[params[:field]]
        h[s[:merchant_id]][:total] += s[params[:field]]
        h[s[:merchant_id]][:name] = names[s[:merchant_id]]
        summary[s[:w_date]] += s[params[:field]]
      end

      fn = "exports/merchants_summary_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户数据汇总") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = ['平台商户简称']
          w_dates.each{ |d| title_data  << d }
          title_data << '总计'
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0' })
          w_dates.each do |k|
            styles << num_style
            types << :float
          end
          styles.unshift(nil).push(num_style)
          types.unshift(:string).push(:float)
          # 加入头部汇总
          row = summary.values.unshift('总计').push(summary.values.inject(0, :+))
          sheet.add_row row, types: types, style: styles
          h.values.select{ |v| v[:total] != 0 }.each do |v|
            row = [v[:name]]
            w_dates.each{ |d| row << v[d] }
            row << v[:total]
            sheet.add_row row, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

  end
end
