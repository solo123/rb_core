# frozen_string_literal: true

module Ns
  class Url_Cms_RequestLogs < AppBase

    before do
      # login_required!
      pooul_user_only!
    end

    # 搜索
    post '/search' do
      dt_rng = Time.at(params[:time_start].to_i)..Time.at(params[:time_end].to_i)
      logs = RequestLog.where(request_at: dt_rng).where(@t || {})
      logs = page(logs)
      tms = Merchant.in(_id: logs.distinct(:merchant_id).compact_blank)
      pms = Merchant.in(_id: logs.distinct(:platform_merchant_id).compact_blank)
      data = logs.map { |log|
        log.as_json(except: [:response_body]) + {
          platform_merchant_name: pms.select{ |pm| pm.id == log.platform_merchant_id }.first.dig(:business, :short_name),
          merchant_name: tms.select{ |tm| tm.id == log.merchant_id }.first.dig(:business, :short_name),
        }
      }
      halt_ok data: data
    end

    # 详情
    get '/detail' do
      log = RequestLog.find(params[:id])
      data =log.merge({
        platform_merchant_name: Merchant.where(_id: log.platform_merchant_id).first.dig(:business, :short_name),
        merchant_name: Merchant.where(_id: log.merchant_id).first.dig(:business, :short_name),
        user_info: User.where(_id: log.user_id),
      })
      halt_ok data: data
    end

    # 导出时间范围内的平台或入驻
    post '/export' do
      export_type = @t.delete(:export_type)
      ExportJob.make_job(export_type: export_type, merchant_id: curr_mid, user_id: curr_uid, cond: @t.to_hash_doc)
      halt_ok
    end

  end
end
