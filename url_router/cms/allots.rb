#frozen_string_literal: true

module Ns
  class Url_Cms_Allots < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      payer = curr_merchant.descendants.find(@t[:payer_merchant_id])
      halt_err :payer_type_err if payer[:business_type] != false
      bc = payer.bank_cards.find(@t[:bank_card_id])
      # 不可以改状态
      @t[:status] = 1
      @t[:platform_merchant_id] = payer[:platform_merchant_id]
      d = Allot.create!(@t)
      halt_ok data: d
    end

    # 编辑
    put '/:id' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?
      d = Allot.find(id)
      payer = d.payer_merchant
      if d.status == 1
        halt_err :status_err unless @t[:status].in?([2, 3])
        halt_err :arrears_limited if @t[:status] == 2 && !payer.arrears && d.total_fee > payer.balance(1)
      else
        halt_err :status_err
      end
      d.update!(@t.slice(:status, :make_at, :memo))
      halt_ok
    end

    # 查询
    post '/search' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      owner_name = @t.delete(:owner_name) if @t && @t[:owner_name]
      qable = Allot.where(platform_merchant_id: curr_mid).where(@t)
      qable = qable.where(owner_name: /#{ owner_name }/) if owner_name.present?
      halt_ok data: page(qable)
    end

  end
end
