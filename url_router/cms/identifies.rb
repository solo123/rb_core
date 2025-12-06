# frozen_string_literal: true

module Ns
  class Url_Cms_Identifies < AppBase

    before do
      login_required!
    end

    post '/search' do
      privs_required! params[:merchant_id], 'Identify/r'

      mids = poc_merchant.merchant_config.desc == 1 ? Merchant.find(params[:merchant_id]).descendant_ids : [params[:merchant_id]]

      qdoc = (@t || {}) + { :merchant_id.in => mids, created_at: params_time_range }
      qable = IdentifyLog.where(qdoc)

      halt_ok data: page(qable.desc(:id))
    end

    get '/:identify_log_id' do |il_id|
      halt_ok data: IdentifyLog.find(il_id)
    end

  end
end
