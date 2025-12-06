#frozen_string_literal: true

module Ns
  class Url_Cms_PreFees < AppBase

    before do
      login_required!
      halt_err :curr_not_platform unless curr_merchant.platform_merchant?
    end

    # 创建
    post '/?' do
      d = PreFee.create!(@t.slice(:fee, :name, :desc) + { platform_merchant_id: curr_mid })
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      PreFee.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      PreFee.find(id).update! @t
      halt_ok
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      PreFee.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end

    # 查询单条
    get '/:id' do |id|
      halt_ok data: PreFee.find(id)
    end

    # 查询当前平台商户所有
    get '/?' do
      halt_ok data: PreFee.where(platform_merchant_id: curr_mid)
    end

  end
end
