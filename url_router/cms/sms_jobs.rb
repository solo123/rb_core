# frozen_string_literal: true

module Ns
  class Url_Cms_SmsJobs < AppBase

    before do
      login_required!
    end

    # 根据日期统计每日或者每月数量
    post '/summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(@t[:platform_merchant_id])
      data = Hash.new(0)
      summary_format = @t[:summary_format] == 'month' ? '%Y-%m' : '%F'
      SmsJob.where(platform_merchant_id: @t[:platform_merchant_id], created_at: params_time_range).each do |sj|
        data[sj.created_at.strftime(summary_format)] += 1
      end
      halt_ok data: data
    end

    # 根据日期统计总量
    post '/total_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(@t[:platform_merchant_id])
      data = Hash.new { |h, k| h[k] = { total: 0, succ: 0, fail: 0, new: 0 } }
      SmsJob.where(platform_merchant_id: @t[:platform_merchant_id], created_at: params_time_range).each do |sj|
        data[sj.created_at.strftime('%F')][:total] += 1
        if sj.status == 'succ'
          data[sj.created_at.strftime('%F')][:succ] += 1
        elsif sj.status == 'new'
          data[sj.created_at.strftime('%F')][:new] += 1
        else
          data[sj.created_at.strftime('%F')][:fail] += 1
        end
      end
      halt_ok data: data
    end

    EXPORT_TOTAL_SUMMARY = {
      date: '日期',
      total: '总量',
      succ: '成功',
      fail: '失败',
      new: '新增',
    }

    # 根据日期导出每日或者每月数量
    post '/export_total_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(@t[:platform_merchant_id])
      data = Hash.new { |h, k| h[k] = { total: 0, succ: 0, fail: 0, new: 0 } }
      SmsJob.where(platform_merchant_id: @t[:platform_merchant_id], created_at: params_time_range).each do |sj|
        data[sj.created_at.strftime('%F')][:total] += 1
        if sj.status == 'succ'
          data[sj.created_at.strftime('%F')][:succ] += 1
        elsif sj.status == 'new'
          data[sj.created_at.strftime('%F')][:new] += 1
        else
          data[sj.created_at.strftime('%F')][:fail] += 1
        end
      end
      fn = "exports/#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "短信发送统计") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_TOTAL_SUMMARY.values
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          EXPORT_TOTAL_SUMMARY.keys.each do |k|
            styles << nil
            types << :string
          end
          data.each do |date, d|
            xlsx_data = [date, d[:total], d[:succ], d[:fail], d[:new]]
            sheet.add_row xlsx_data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end

      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 当前月份+短信类型统计
    get '/pooul_count_summary' do
      pooul_user_only!
      data = Hash.new(0)
      SmsJob.where(created_at: Date.current.all_month).each do |sj|
        data[:total] += 1
        data[sj.sms_type] += 1
      end
      halt_ok data: data
    end

    # 发送记录
    post '/search' do
      pooul_user_only!
      data = page(SmsJob.where(@t))
      mids = data.pluck(:merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        d.merge(merchant_short_name: names[d.merchant_id]['short_name'])
      }
      halt_ok data: data
    end

  end
end
