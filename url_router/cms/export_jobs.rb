# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_ExportJobs < AppBase

    before do
      login_required!
    end

    # 普尔后台搜索
    post '/p_search' do
      pooul_user_only!

      arr = curr_merchant
      jobs = ExportJob.where(merchant_id: curr_merchant).where(@t.to_h)

      halt_ok data: page(jobs)
    end

    # 商户后台搜索
    post '/search' do
      arr = curr_merchant.descendant_ids << curr_mid
      jobs = ExportJob.where(:merchant_id.in => arr).where(@t.to_h)

      halt_ok data: page(jobs)
    end

  end
end
