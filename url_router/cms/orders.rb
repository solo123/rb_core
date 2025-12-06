#frozen_string_literal: true

module Ns
  class Url_Cms_Orders < AppBase

    before do
      login_required!
    end

    # total_fee            总金额
    # interest_template_id 利息模板
    # period_num           分期期数
    # start_at             起始日期
    # start_repay_at       起始还款日
    # capital_fees         每期还的本金数组
    post '/periods_plan' do
      it = InterestTemplate.find(@t[:interest_template_id])
      arr = []
      case it.cycle_type
      when 1
        rate = it.year_rate.to_d / 12 / 1000000
        actual_total_fee = (@t[:total_fee].to_d * rate * ((1 + rate) ** @t[:period_num].to_i) / (((1 + rate) ** @t[:period_num].to_i) - 1)).round(0).to_i
        repay_total_fee = 0
        @t[:period_num].times do |i|
          arr[i] = { total_fee: actual_total_fee }
          arr[i][:interest_fee] = ((@t[:total_fee] - repay_total_fee).to_d * rate).round(0).to_i
          arr[i][:capital_fee] = actual_total_fee - arr[i][:interest_fee]
          repay_total_fee += arr[i][:capital_fee]
        end
      when 2
        rate = it.year_rate.to_d / 12 / 1000000
        capital_fee = (@t[:total_fee].to_d / @t[:period_num]).round(0).to_i
        repay_total_fee = 0
        @t[:period_num].times do |i|
          arr[i] = { capital_fee: capital_fee }
          arr[i][:interest_fee] = ((@t[:total_fee] - repay_total_fee).to_d * rate).round(0).to_i
          arr[i][:total_fee] = capital_fee + arr[i][:interest_fee]
          repay_total_fee += capital_fee
        end
      when 3
        rate = it.year_rate.to_d / 12 / 1000000
        @t[:period_num].times do |i|
          arr[i] = { interest_fee: (@t[:total_fee].to_d * rate).round(0).to_i }
          arr[i][:capital_fee] = (i == (@t[:period_num] - 1) ? @t[:total_fee] : 0)
          arr[i][:total_fee] = arr[i][:capital_fee] + arr[i][:interest_fee]
        end
      when 4
        halt_err :capital_fees_err if @t[:capital_fees].inject(&:+) != @t[:total_fee]
        rate = it.year_rate.to_d / 12 / 1000000
        repay_total_fee = 0
        @t[:period_num].times do |i|
          arr[i] = { interest_fee: ((@t[:total_fee] - repay_total_fee).to_d * rate).round(0).to_i }
          arr[i][:capital_fee] = @t[:capital_fees][i]
          arr[i][:total_fee] = arr[i][:capital_fee] + arr[i][:interest_fee]
          repay_total_fee += @t[:capital_fees][i]
        end
      else
      end
      @t[:period_num].times do |i|
        if i == 0
          arr[i].merge!({ start_at: @t[:start_at], expire_at: @t[:start_repay_at] })
        else
          arr[i].merge!({ start_at: (@t[:start_repay_at].to_date + (i - 1).month + 1.day).strftime('%F'), expire_at: (@t[:start_repay_at].to_date + i.month).strftime('%F') })
        end
      end
      halt_ok data: arr
    end

    # 创建
    post '/?' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(@t[:merchant_id])
      if @t[:is_period] && @t[:interest_template_id].present?
        # 分期并且有利息模板
        @t[:interest_template_back] = InterestTemplate.find(@t.delete(:interest_template_id)).as_json
      elsif !@t[:is_period]
        # 不分期
        @t[:credit_order_temps] = [{
          capital_fee: @t[:total_fee],
          interest_fee: 0,
          start_at: @t[:start_at],
          expire_at: @t[:start_repay_at],
        }]
        @t[:interest_template_back] = {
          have_punish: false,
          have_break: false,
          repay_order: [1, 2, 3, 4]
        }
      elsif @t[:is_period] && @t[:interest_template_id].blank?
        # 分期却没有利息模板，自定义分期
      end
      o = Order.create!(@t)
      halt_ok data: o
    end

    # 编辑
    put '/:id' do |id|
      o = Order.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(o[:merchant_id])
      if @t[:is_period] && @t[:interest_template_id].present?
        # 分期并且有利息模板
        @t[:interest_template_back] = InterestTemplate.find(@t.delete(:interest_template_id)).as_json
      elsif !@t[:is_period]
        # 不分期
        @t[:credit_order_temps] = [{
          capital_fee: @t[:total_fee],
          interest_fee: 0,
          start_at: @t[:start_at],
          expire_at: @t[:start_repay_at],
        }]
        @t[:interest_template_back] = {
          have_punish: false,
          have_break: false,
          repay_order: [1, 2, 3, 4]
        }
      elsif @t[:is_period] && @t[:interest_template_id].blank?
        # 分期却没有利息模板，自定义分期
      end
      o = o.update!(@t)
      halt_ok data: o
    end

    # 审核
    put '/:id/audit' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?

      o = Order.where(:merchant_id.in => curr_merchant.descendant_ids).find(id)
      tc = Time.current
      halt_err :midnight_cannot_audit if tc.strftime('%H') == '00'
      halt_err :order_status_err if o.status != -1
      status = @t[:status] ? 0 : 3
      o.update!(status: status)
      AuditLog::Order.create(order_id: o.id, user_id: curr_uid, status: status, audit_note: @t[:audit_note])
      halt_ok
    end

    # 批量审核
    post '/batch_audit' do
      halt_err :not_platform unless curr_merchant.platform_merchant?

      orders = Order.where(:merchant_id.in => curr_merchant.descendant_ids, :_id.in => @t[:_ids])
      order_status = orders.map(&:status).uniq
      halt_err :order_status_err if order_status.length != 1 || order_status[0] != -1
      status = @t[:status] ? 0 : 3
      orders.each do |o|
        o.update!(status: status)
        AuditLog::Order.create(order_id: o.id, user_id: curr_uid, status: status, audit_note: @t[:audit_note])
      end
      halt_ok
    end

    # 搜索
    post '/search' do
      qable = Order.where(:merchant_id.in => (curr_merchant.descendant_ids << curr_mid)).where(@t || {})

      halt_ok data: page(qable)
    end

    # 详情
    get '/:id/detail' do |id|
      o = Order.find(id)
      halt_ok data: o.merge(credit_orders: o.credit_orders)
    end

    # 取消订单
    put '/:id/cancel' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?

      o = Order.where(:merchant_id.in => curr_merchant.descendant_ids).find(id)
      halt_err :order_status_err unless o.status == -1
      o.update!(status: 3)
      AuditLog::Order.create(order_id: o.id, user_id: curr_uid, status: 3, audit_note: @t[:audit_note])
      halt_ok
    end

    # 终止订单
    put '/:id/stop' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?

      o = Order.where(:merchant_id.in => curr_merchant.descendant_ids).find(id)
      halt_err :order_status_err unless o.status.in?([0, 1, 2])
      o.update!(status: 4)
      AuditLog::Order.create(order_id: o.id, user_id: curr_uid, status: 4, audit_note: @t[:audit_note])
      halt_ok
    end

  end
end
