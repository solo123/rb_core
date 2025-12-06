# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms < AppBase

    # 获取系统的公钥
    get '/pooul_public_key' do
      halt_ok data: POOUL_JWT_RSA_KEYS[:public].to_s
    end

    # 读取商户特殊配置
    get '/merchant_config' do
      m = Merchant.find(params[:merchant_id])
      halt_ok data: m.merchant_config.merge({
        platform_merchant_id: m[:platform_merchant_id],
        platform_merchant_info: (m.tenant_merchant? ? m.platform_merchant.basic_info.merge(m.platform_merchant&.cmbc_config.to_h) : nil)
      })
    end

    # 获取某个角色拥有哪些权限
    get '/role_privs/:role_id' do |role_id|
      role = Role.find(role_id)
      if role === Role::Basic
        halt_ok data: role.have_privs
      else
        halt_ok data: role.basic.have_privs - role.lack_privs
      end
    end

  end
end
