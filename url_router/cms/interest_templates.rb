#frozen_string_literal: true

module Ns
  class Url_Cms_InterestTemplates < AppBase

    before do
      login_required!
    end

    # 查询平台下全部
    get '/all' do
      # halt_err :not_platform unless curr_merchant.platform_merchant?
      mid = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      halt_ok data: InterestTemplate.where(platform_merchant_id: mid)
    end

    # 创建
    post '/?' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      halt_err :year_rate_cannot_zero if @t[:cycle_type].to_i == 1 && @t[:year_rate].to_i == 0
      it = InterestTemplate.create!(@t.merge({ platform_merchant_id: curr_mid }))
      halt_ok data: it
    end

    # 查询单个
    get '/:id' do |id|
      # halt_err :not_platform unless curr_merchant.platform_merchant?
      # halt_ok data: InterestTemplate.where(platform_merchant_id: curr_mid).find(id)
      halt_ok data: InterestTemplate.find(id)
    end

    # 更新
    put '/:id' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?
      InterestTemplate.where(platform_merchant_id: curr_mid).find(id).update!(@t)
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?
      InterestTemplate.where(platform_merchant_id: curr_mid).find(id).destroy
      halt_ok
    end

  end
end
