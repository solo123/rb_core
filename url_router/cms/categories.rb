#frozen_string_literal: true

module Ns
  class Url_Cms_Categories < AppBase

    before do
      login_required!
      halt_err :not_platform unless curr_merchant.platform_merchant?
    end

    # category变种，医美需要针对不同入驻商户有变种
    post '/category_variant' do
      CategoryVariant.create!(@t)
      halt_ok
    end

    # 针对入驻商户查看是否有变种
    get '/category_variant' do
      halt_ok data: CategoryVariant.where(merchant_id: params[:merchant_id], status: 1)
    end

    # 更新某个入驻的category变种，医美需要此接口停用变种，兼容入驻商户用默认rate
    put '/category_variant' do
      CategoryVariant.where(@t.slice(:_id).merge({ merchant_id: params[:merchant_id] })).update_all(@t)
      halt_ok
    end

    # 查询rate
    get '/search_rate' do
      c = Category.find(@t[:category_id])
      halt_ok data: c.get_rate(@t[:merchant_id])
    end

    # 创建
    post '/?' do
      Category.create!(@t)
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      c = Category.find(id)
      c.update!(@t)
      halt_ok
    end

    # 查找
    post '/search' do
      qable = Category.where(merchant_id: params[:merchant_id])
                      .where(@t.slice(:status, :parent_id))
                      .where({ 'name' => /#{ @t[:name] }/ })
      halt_ok data: qable
    end

  end
end
