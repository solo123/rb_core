# frozen_string_literal: true

module Ns
  class Url_FrontJumps < AppBase
    include NginxHelpers

    # 中投签约 前端不能接收post去静态页面，帮前端做跳转
    post '/to_merchant_detail' do
      m = Merchant.find(params[:merchant_id])
      if m.dig(:zt_info, :weburl).to_s.present?
        query = {
          redirect_type: m.dig(:zt_info, :redirect_type).to_s,
          redirect_path: URI::encode(m.dig(:zt_info, :redirect_path).to_s),
        }
        url = m.dig(:zt_info, :weburl).to_s
        if url.split('?').length > 1
          url = url + '&' + query.to_param
        else
          url = url + '?' + query.to_param
        end
      else
        url = MyEnv.config[:mch_domain_url] + '/home/tenant_merchant_detail?merchant_id=' + params[:merchant_id]
      end
      redirect url
    end

    # 通联网关 前端不能接收post去静态页面，帮前端做跳转
    post '/to_gateway_pay_detail' do
      o = PayOrder.find(@t[:cusorderid])
      query = {
        trade_id: o.id.to_s,
        merchant_id: o.merchant_id.to_s,
        total_fee: o[:total_fee].to_s,
        redirect_type: o[:redirect_type].to_s,
        redirect_path: URI::encode(o[:redirect_path].to_s),
      }
      redirect_path = URI::encode(o[:redirect_path].to_s)
      url = o.returl.to_s + '?' + query.to_param
      redirect url
    end

  end
end
