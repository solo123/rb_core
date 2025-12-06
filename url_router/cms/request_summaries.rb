# frozen_string_literal: true

module Ns
  class Url_Cms_RequestSummaries < AppBase

    before do
      # login_required!
      pooul_user_only!
    end

    # 时间维度
    get '/summary_by_date' do
      total = Hash.new(0)
      data = Hash.new { |h, k| h[k] = Hash.new(0) }
      # 暂时只计算summary中有的
      dt_rng = params[:date_start].to_date..params[:date_end].to_date
      qable = RequestSummary.where(w_date: dt_rng)
      qable = qable.where(platform_merchant_id: params[:platform_merchant_id]) if params[:platform_merchant_id].present?
      qable.each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            total[k2] += v2
            data[d.w_date][k2] += v2
          end if k == 'total'
        end
      end

      halt_ok data: { total: total, data: data }
    end

    # 场景维度
    get '/summary_by_scene' do
      total = Hash.new(0)
      data = Hash.new { |h, k| h[k] = Hash.new(0) }
      # 暂时只计算summary中有的
      dt_rng = params[:date_start].to_date..params[:date_end].to_date
      qable = RequestSummary.where(w_date: dt_rng)
      qable = qable.where(platform_merchant_id: params[:platform_merchant_id]) if params[:platform_merchant_id].present?
      qable.each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            total[k2] += v2
            data[k][k2] += v2
          end if k != 'total'
        end
      end

      halt_ok data: { total: total, data: data }
    end

    # 平台商户维度
    get '/summary_by_platform' do
      total = Hash.new(0)
      data = Hash.new { |h, k| h[k] = Hash.new(0) }
      # 暂时只计算summary中有的
      dt_rng = params[:date_start].to_date..params[:date_end].to_date
      qable = RequestSummary.where(w_date: dt_rng)
      if params[:partner_merchant_id].present?
        pm_ids = PartnerMerchant.find(params[:partner_merchant_id]).descendants.where(_type: 'Ns::PlatformMerchant').pluck(:_id)
        qable = qable.where(:platform_merchant_id.in => pm_ids)
      end
      qable.each do |d|
        d.summary.each do |k, v|
          v.each do |k2, v2|
            total[k2] += v2
            data[d.platform_merchant_id][k2] += v2
          end if k == 'total'
        end
      end

      platform_merchant_names = PlatformMerchant.in(_id: data.keys).map { |m| [m.id, m.dig(:business, :short_name)] }.to_h

      halt_ok data: { total: total, data: data, platform_merchant_names: platform_merchant_names }
    end

  end
end
