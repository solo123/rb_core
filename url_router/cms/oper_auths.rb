#frozen_string_literal: true

module Ns
  class Url_Cms_OperAuths < AppBase

    before do
      login_required!
    end

    get '/?' do
      mids = curr_merchant.descendant_ids << curr_mid
      halt_ok data: OperAuth.in(merchant_id: mids)
    end

    # 查询单条授权详情
    get '/:id' do |id|
      # privs_required! params[:merchant_id], 'OperAuth/r'
      mids = curr_merchant.descendant_ids << curr_mid
      halt_ok data: OperAuth.in(merchant_id: mids).find(id)
    end

  end
end
