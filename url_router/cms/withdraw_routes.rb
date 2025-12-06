#frozen_string_literal: true

module Ns
  class Url_Cms_WithdrawRoutes < AppBase
    before do
      login_required!
    end
    
    post '/?' do
      pooul_user_only!
      doc = WithdrawRoute.create! @t
      halt_ok data: doc
    end

    # 删除
    delete '/:route_id' do |route_id|
      pooul_user_only!
      WithdrawRoute.find(route_id).destroy
      halt_ok
    end

    # 修改
    put '/:route_id' do |route_id|
      pooul_user_only!
      WithdrawRoute.find(route_id).update! @t
      halt_ok
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      pooul_user_only!
      WithdrawRoute.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end

    # 查询信息
    get '/:route_id' do |route_id|
      pooul_user_only!
      halt_ok data: WithdrawRoute.find(route_id)
    end

    get '/?' do
      halt_ok data: WithdrawRoute.where(merchant_id: params[:merchant_id] || curr_mid)
    end

    post '/search' do
      pooul_user_only!
      data = page_by_skip(WithdrawRoute.where(@t || {}).desc(:_id))
      mids = data.pluck(:merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        d.merge(merchant_short_name: names[d.merchant_id]['short_name'])
      }
      halt_ok data: data
    end

    get '/:route_id/balance' do |route_id|
      halt_ok data: WithdrawRoute.find(route_id).balance
    end

  end
end
