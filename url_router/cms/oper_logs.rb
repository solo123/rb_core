#frozen_string_literal: true

module Ns
  class Url_Cms_OperLogs < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      m = curr_merchant
      @t[:merchant_id] = m.id
      @t[:merchant_name] = m.dig(:business, :short_name)
      pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      if pm_id.present?
        @t[:platform_merchant_id] = pm_id
        @t[:platform_merchant_name] = Merchant.find(pm_id).dig(:business, :short_name)
      end
      @t[:user_id] = curr_uid
      @t[:mobile] = curr_user[:mobile]
      @t[:oper_at] = Time.current
      OperLog.create(@t)
      halt_ok
    end

    # 查询
    post '/search' do
      pooul_user_only!
      d = OperLog.where(@t || {})
      halt_ok data: page(d)
    end

  end
end
