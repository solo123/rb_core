# frozen_string_literal: true

module Ns
  class Url_Web_Public_Merchants < AppBase

    # 根据当前商户来查询行业模板
    get '/:mid/industry_template' do |mid|
      m = Merchant.find(mid)
      if m.tenant_merchant?
        if m.platform_merchant[:industry_template_id].present?
          it = IndustryTemplate.find(m.platform_merchant[:industry_template_id])
        else
          it = IndustryTemplate.where(is_default: true).first
        end
      else
        if m[:industry_template_id].present?
          it = IndustryTemplate.find(m[:industry_template_id])
        else
          it = IndustryTemplate.where(is_default: true).first
        end
      end
      halt_ok data: it
    end

    # 获取苏宁开户url
    post '/:mid/snb_open_url' do |mid|
      m = Merchant.find(mid)
      halt_err :snb_open_completed if m.dig(:snb_info, :acctNbr)
      m.partial_update(
        'snb_info.redirect_type' => @t[:redirect_type],
        'snb_info.redirect_path' => @t[:redirect_path],
        'snb_info.notify_url' => @t[:notify_url],
      )
      halt_ok data: MyEnv.config[:mch_domain_url] + '/mobile/snb_open_one?merchant_id=' + m.id
    end

    # 个人开通苏宁子账簿
    put '/:mid/snb_personal_open' do |mid|
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?
      bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first

      doc = SnbUtils.personal_open_acc(m, bc)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业开通苏宁子账簿
    put '/:mid/snb_corporate_open' do |mid|
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?
      if @t && @t[:bank_card_id].present?
        bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first
      else
        bc = BankCard.where(merchant_id: m.id, _id: m[:snb_info][:bank_card_id]).first
      end

      doc = SnbUtils.corporate_open_acc(m, bc)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业开通苏宁子账簿，查询开户结果
    get '/:mid/open_query' do |mid|
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?

      doc = SnbUtils.open_query(m)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业开通苏宁子账簿，打款金额验证
    post '/:mid/pay_check' do |mid|
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?

      halt_err :pay_check_condition_not_met if m.dig(:snb_info, :reqDate).blank?
      doc = SnbUtils.pay_check(m, @t[:fee])
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

  end
end
