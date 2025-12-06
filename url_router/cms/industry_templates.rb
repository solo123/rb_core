#frozen_string_literal: true

module Ns
  class Url_Cms_IndustryTemplates < AppBase

    before do
      pooul_user_only!
    end

    # 获取已有适用行业
    get '/industry_names' do
      halt_ok data: IndustryTemplate.where({}).distinct(:industry_name)
    end

    # 创建
    post '/?' do
      @t.delete(:is_default)
      @t.delete(:use_count)
      d = IndustryTemplate.create(@t)
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      it = IndustryTemplate.find(id)
      halt_err :modify_forbidden if it.use_count > 0
      it.destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      @t.delete(:is_default)
      @t.delete(:use_count)
      IndustryTemplate.find(id).update!(@t)
      halt_ok
    end

    # 查询单个
    get '/:id' do |id|
      halt_ok data: IndustryTemplate.find(id)
    end

    # 搜索
    post '/search' do
      datas = IndustryTemplate
      datas = datas.where(in_name: /#{ @t.delete(:in_name) }/) if @t && @t[:in_name]
      datas = datas.where(@t || {})

      halt_ok data: page(datas)
    end

    # 设为默认
    post '/:id/set_default' do |id|
      default = IndustryTemplate.where(is_default: true).first
      default.update!(is_default: false, use_count: PlatformMerchant.where(industry_template_id: default.id).count) if default
      IndustryTemplate.find(id).update!({ is_default: true, use_count: PlatformMerchant.where(industry_template_id: nil).count })
      halt_ok
    end

  end
end
