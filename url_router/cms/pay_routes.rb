#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
module Ns
  class Url_Cms_PayRoutes < AppBase
    before do
      pooul_user_only!
    end

    # 渠道编码	渠道名称
    # SWIFT	威富通MD5
    # SWIFTR	威富通RSA
    # CITIC_ALI	支付宝直连
    # CITIC_WECHAT	微信直连
    # UNIPAY	银联分期（乐百分）
    
    post '/?' do
      if @t[:channel_name].downcase == 'ztfzout'
        m = Merchant.find(@t[:merchant_id])
        mc = (m.tenant_merchant? ? m.platform_merchant : m).merchant_config
        @t.merge!({
          zt_platmerid: mc[:zt_platmerid],
          zt_platpwd: mc[:zt_platpwd],
          zt_platpfx: mc[:zt_platpfx],
          zt_platpfx_id: mc[:merchant_id],
          zt_bill_user: mc[:zt_bill_user],
          zt_bill_pwd: mc[:zt_bill_pwd],
        })
      end
      k = PayRoute.Constget(@t.delete(:channel_name).downcase)
      doc = k.create! @t
      halt_ok data: doc
    end

    # 删除
    delete '/:route_id' do |route_id|
      PayRoute.find(route_id).destroy
      halt_ok
    end

    # 修改
    put '/:route_id' do |route_id|
      PayRoute.find(route_id).update! @t
      halt_ok
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      PayRoute.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end

    # 查询信息
    get '/:route_id' do |route_id|
      halt_ok data: PayRoute.find(route_id)
    end

    get '/?' do
      halt_ok data: PayRoute.where(merchant_id: params[:merchant_id] || curr_mid)
    end

    post '/search' do
      data = page_by_skip(PayRoute.where(@t || {}).desc(:_id))
      mids = data.pluck(:merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        d.merge(merchant_short_name: names[d.merchant_id]['short_name'])
      }
      halt_ok data: data
    end

    # 中投分账外部支付路由，查询收益商户的余额
    get '/:route_id/profit_balance' do |route_id|
      pr = PayRoute.find(route_id)
      halt_err :route_not_ztfzout if pr._type != 'Ns::PayRoute::Ztfzout'
      halt_ok data: pr.profit_balance
    end

    # 中投分账外部支付路由，收益商户的提现
    post '/:route_id/profit_withdraw' do |route_id|
      pr = PayRoute.find(route_id)
      halt_err :route_not_ztfzout if pr._type != 'Ns::PayRoute::Ztfzout'
      doc = pr.profit_withdraw(@t[:fee])
      if doc[:ret]
        halt_ok data: doc[:self_withdraw_id]
      else
        resp = doc[:resp]
        msg = [resp[:message][:data][:head][:respcode], resp[:message][:data][:head][:respmsg]].join(',')
        halt_err :profit_withdraw_fail, msg: msg, data: doc[:self_withdraw_id]
      end
    end


  end
end
