# frozen_string_literal: true

module Ns
  class Url_Cms_SysConfigs < AppBase

    before do
      login_required!
    end

    # 修改
    put '/?' do
      pooul_superuser_only!
      sc = SysConfig.first
      sc = SysConfig.create!({}) unless sc.present?
      sc.update(@t)
      halt_ok
    end

    # 全部获取
    get '/?' do
      pooul_superuser_only!
      halt_ok data: SysConfig.first
    end

    # 单个获取
    get '/sms_merchant_id' do
      halt_ok data: SysConfig.first.dig(:pooul_pay, :sms_merchant_id)
    end

    # 获取所有的err_msgs
    post '/err_msgs' do
      pooul_superuser_only!
      qdoc = @t || {}
      halt_ok data: page_by_skip(ErrMsg.where(qdoc))
    end

    # 更新err_msg中文提示
    post '/change_err_msg' do
      pooul_superuser_only!
      ErrMsg.find(@t[:_id]).update(@t.slice(:msg, :code))
      halt_ok
    end

  end
end
