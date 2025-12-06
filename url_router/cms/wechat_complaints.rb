#frozen_string_literal: true

module Ns
  class Url_Cms_WechatComplaints < AppBase

    before do
      # login_required!
      pooul_user_only!
    end

    # 列表
    get '/list' do
      url = 'https://api.mch.weixin.qq.com/v3/merchant-service/complaints-v2'
      doc = {
        limit: params['limit'],
        offset: params['offset'],
        begin_date: params['begin_date'],
        end_date: params['end_date']
      }
      url = url + '?' + doc.to_param
      resp = HTTParty.get(url, headers: v3_headers('GET', url, ''))
      data = Json(resp.body)
      data[:data] = data[:data].map { |d|
        d[:payer_phone] = v3_decrypt(d[:payer_phone]) if d[:payer_phone]
        d
      }
      halt_ok data: data
    end

    # 详情
    get '/detail' do
      url = 'https://api.mch.weixin.qq.com/v3/merchant-service/complaints-v2/' + params[:complaint_id]
      resp = HTTParty.get(url, headers: v3_headers('GET', url, ''))
      data = Json(resp.body)
      data[:payer_phone] = v3_decrypt(data[:payer_phone]) if data[:payer_phone]
      halt_ok data: data
    end

    # 协商历史
    get '/histories' do
      url = 'https://api.mch.weixin.qq.com/v3/merchant-service/complaints-v2/' + params[:complaint_id] + '/negotiation-historys'
      doc = {
        limit: params['limit'],
        offset: params['offset'],
      }
      url = url + '?' + doc.to_param
      resp = HTTParty.get(url, headers: v3_headers('GET', url, ''))
      halt_ok data: resp
    end

  end
end
