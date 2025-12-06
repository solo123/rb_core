# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_Withdraw < AppBase

    before do
      login_required!
    end

    # 当日提现失败的提现id
    get '/auto_summary' do
      ids = Debug.where(title: 'auto_withdraw_failed', created_at: { '$gt' => Date.current.beginning_of_day }).pluck(:withdraw_id)
      halt_ok data: ids
    end

    # 搜索
    post '/search' do
      pooul_user_only!
      qdoc = {
        merchant_id: params[:merchant_id],
        created_at: params_time_range,
        status: @t[:status],
      }.compact_blank

      data = Withdraw.where(qdoc)

      if @t[:ids].present?
        data = data.in(_id: @t[:ids])
      end

      halt_ok data: page(data)
    end

    #GET /cms/withdraw?merchant_id=#{平台/入驻商户merchant_id}&page_size=&time_start=&time_end=
    get '/list' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      qdoc = {
        merchant_id: params[:merchant_id],
        created_at: params_time_range
      }.compact_blank

      m = Merchant.find(params[:merchant_id])
      bc = BankCard.where(_id: m.dig(:zt_info, :verify_bank_card_id)).first

      halt_ok data: page(Withdraw.where(qdoc)).map { |w|
        w.withdraw_type == 3 ? (w.as_json.except('debug') + { bank_card_info: bc }) : w.as_json.except('debug')
      }
    end

    get '/details/:withdraw_id' do |wid|
      w = Withdraw.find(wid)
      privs_required! w.merchant, 'Bill/r'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(w[:merchant_id])

      halt_ok data: w
    end

  end
end
