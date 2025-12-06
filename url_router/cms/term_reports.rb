# frozen_string_literal: true

module Ns
  class Url_Cms_TermReports < AppBase

    before do
      # login_required!
    end

    # 报备设备
    post '/add' do
      pooul_user_only!
      u = User::PosUser.find(@t[:pos_user_id])
      sn = u.user_name.split('-').last
      tr = TermReport.create!(@t.slice(:merchant_id, :province, :city, :area, :address) + { sn: sn })
      r = tr.add
      if r[:ret]
        halt_ok
      else
        halt_err msg: r[:msg]
      end
    end

    # 中投报备
    post '/zt_add' do
      pooul_user_only!
      tr = TermReport.create!(@t.slice(:route_id, :area_code, :address, :chltype) + {
        term_channel: 'zt',
        area_code: '440304',
        address: '福强路3030号',
      })
      r = tr.zt_add
      if r[:code] == 0
        halt_ok
      else
        halt_err msg: r[:msg]
      end
    end

    # 中投分账报备
    post '/ztfz_add' do
      pooul_user_only!
      tr = TermReport.create!(@t.slice(:route_id, :area_code, :address, :chltype) + {
        term_channel: 'ztfz',
        area_code: '440304',
        address: '福强路3030号',
      })
      r = tr.ztfz_add
      if r[:code] == 0
        halt_ok
      else
        halt_err msg: r[:msg]
      end
    end

  end
end
