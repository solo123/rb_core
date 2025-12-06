# frozen_string_literal: true

module Ns
  class Url_Cms_SmsRecharges < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      @t.extract!(:status)
      d = SmsRecharge.create! @t
      halt_ok data: d
    end

    # 修改
    put '/:id' do |id|
      pooul_user_only!

      d = SmsRecharge.find(id).tap { |e| e.update! @t.slice(:status) }
      halt_ok data: d
    end

    # 查询
    get '/:id' do |id|
      d = SmsRecharge.find(id)
      halt_ok data: d
    end

    # 搜索
    post '/search' do
      d = SmsRecharge.where(@t.extract!(:platform_merchant_id))
      data = page(d.where(@t || {}))
      mids = data.pluck(:platform_merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        d.merge(platform_merchant_short_name: names[d[:platform_merchant_id]]['short_name'])
      }
      halt_ok data: data
    end

  end
end
