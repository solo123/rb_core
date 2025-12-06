# frozen_string_literal: true

module Ns
  class Url_Web_Inside_Merchants < AppBase

    before do
      @t = get_body_raw
      @t = JSON::JWT.decode(@t, Ns::POOUL_INSIDE_JWT_RSA_KEYS[:public]) if @t.present?
    end

    # 查询商户
    get '/:mid' do |mid|
      m = Merchant.find(mid)
      m.merge!(role_info: Role.where(_id: m[:role_id]).first) if m[:role_id].present?
      m.merge!(platform_merchant_info: m.platform_merchant.basic_info) if m[:platform_merchant_id].present?
      m.merge!(role_template_info: RoleTemplate.where(_id: m[:role_template_id]).first) if m[:role_template_id].present?
      halt_ok inside: true, data: m
    end

  end
end
