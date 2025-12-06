# frozen_string_literal: true

module Ns
  class Url_Cms_SettleState < AppBase

    before do
      pooul_user_only!
    end

    # 对账完成要结算
    get '/?' do
      date = Date.parse(params[:date])
      pm = PlatformMerchant.find(params[:merchant_id])
      mc = MerchantConfig.find_by(merchant_id: params[:merchant_id])
      # 分销易流水查询
      cmbc_trans = EcpRedund.where(platform_merchant_id: pm.id, transDate: date)
      err = []
      mc[:settle_info].each do |info|
        # 中投这边工作日才结算
        if info[:channel_name].downcase == 'zt'
          w_date = date
          q = {
            year: w_date.year,
            month: w_date.month,
            day: w_date.day
          }
          ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
          next unless ztfz_settle
          w_date = w_date.yesterday
          # 循环往前找到上一个结算日
          pull_sign = true
          while pull_sign do
            q = {
              year: w_date.year,
              month: w_date.month,
              day: w_date.day
            }
            ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
            if ztfz_settle
              pull_sign = false
            else
              w_date = w_date.yesterday
            end
          end
        else
          w_date = date.yesterday
        end
        pos = PayOrder.Constget(info[:channel_name].downcase).where(:created_at.gte => w_date.beginning_of_day.to_i, :created_at.lt => date.beginning_of_day.to_i, :merchant_id.in => pm.descendant_ids, settle_state: 2)
        ros = RefundOrder.Constget(info[:channel_name].downcase).includes(:pay_order).where(:created_at.gte => w_date.beginning_of_day.to_i, :created_at.lt => date.beginning_of_day.to_i, :merchant_id.in => pm.descendant_ids, settle_state: 2)
        po_fee_sum = pos.inject(0){ |sum, po| sum + po[:settle_fee] }
        ro_fee_sum = 0
        ros.each do |ro|
          ro_fee_sum += (ro.refund_fee - calc_trade_fee(ro.refund_fee, ro.pay_order.settle_rate))
        end
        tran = cmbc_trans.select{ |tran| tran[:rcvAcctNumber] == info[:settle_num] && tran[:rcvAcctName] == info[:settle_name] }.first
        if tran.blank?
          err << { title: 'settle_notify_tran_err', body: { merchant_id: mc.merchant_id, po_fee_sum: po_fee_sum, ro_fee_sum: ro_fee_sum, settle_info: info } }
        end
        if tran[:amount].to_s.to_cent == po_fee_sum - ro_fee_sum
          pos.update_all(settle_state: 3)
          ros.update_all(settle_state: 3)
        else
          err << { title: 'settle_notify_with_fee_err', body: { merchant_id: mc.merchant_id, po_fee_sum: po_fee_sum, ro_fee_sum: ro_fee_sum, settle_info: info, amount: tran[:amount].to_s.to_cent } }
        end
        # 接口返回
        halt_ok data: err
      end
    end

  end
end
