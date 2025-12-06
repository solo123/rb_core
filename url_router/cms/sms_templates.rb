# frozen_string_literal: true

module Ns
  class Url_Cms_SmsTemplates < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      d = SmsTemplate.create! @t
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      SmsTemplate.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      @t.delete(:platform_merchant_id)
      d = SmsTemplate.find(id).tap { |e| e.update! @t }
      halt_ok data: d
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      SmsTemplate.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end

    # 查询
    get '/:id' do |id|
      d = SmsTemplate.find(id)
      halt_ok data: d
    end

    # 搜索
    post '/search' do
      d = SmsTemplate.where(@t.extract!(:platform_merchant_id))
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
