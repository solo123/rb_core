# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Paygate < AppBase

    before do
      # @js_app[:jwt] = params[:jwt].present? ? params[:jwt] == '1' : true
      #
      # if jwt?
      #   _mch_id   = JSON::JWT.decode(req_body, :skip_verification)['merchant_id']
      #   _merchant = Merchant.find(_mch_id)
      #   @req_doc  = _merchant.jwt_decode!(req_body)
      #   # self.curr_merchant = _merchant
      # else
      #   @req_doc = req_body_json!
      # end

      self.curr_merchant = Merchant.find(@t[:merchant_id]) rescue halt_err('merchant_id_not_found')
      halt_err('merchant_status_err') unless curr_merchant.status_valid?
      halt_err 'sign_err' unless params[:sign] == '0' || @t.md5_sign_ok?(curr_merchant.share_key)
      # on_timeout(5, timeout_err: 5)
      on_finish do |doc|
        halt_ok **doc.data_md5_sign!(curr_merchant.share_key)
      end
    end

    def dispatch_route(merchant_id, pay_type, settle_type: 1)
      t = PayRoute.where(merchant_id: merchant_id, pay_type: pay_type, channel_type: settle_type).pluck(:id).sample
      #t = PayRoute.where(merchant_id: merchant_id, pay_type: pay_type, channel_type: settle_type)
      # puts "t size is#{t.gt(priority: 0).size}"

      target_route = PayRoute.find(t)
        #puts "target route is #{target_route.channel_key}"
    rescue
      halt_err('no_route_err')
    end


    def dispatch_route_multi(merchant_id, pay_type, total_fee, settle_type: 1)
      t = PayRoute.where(merchant_id: merchant_id, pay_type: pay_type, channel_type: settle_type).pluck(:id).sample
      picked_route = PayRoute.find(t)
      # if picked_route
      #   puts "point d is #{picked_route} "
      #   redis = Redis.new
      #   puts "point i "
      #   key = "route-#{picked_route}-" + Time.current.strftime("%Y%m%d")
      #   puts "point j "
      #   count_limit = redis.hget(key, "count_limit")
      #   puts "point k "
      #   daily_limit = redis.hget(key, "daily_limit")
      #   pay_route = PayRoute.find(picked_route)
      #   top_limit = pay_route.amount_limit_top
      #   puts "point m "
      #   btm_limit = pay_route.amount_limit_btm
      #   puts "point j "
      #   puts "point c"
      #   puts "SELECTED ROUTE IS #{picked_route}, Daily_access_amount is#{pay_route.daily_limit}, Daily_access_count is #{pay_route.count_limit}, Daily_access_amount now is #{daily_limit}, Daily_access_count now is #{count_limit}， Top_limit is #{top_limit}, Btm_limit is #{btm_limit}"
      # end
    rescue
      halt_err('no_route_err')
    end


    # 发起支付
    apost '/:partner_code/pay' do
      if @t[:pay_type] == 'common.micro'
        if %w[10 11 12 13 14 15].include?(@t[:auth_code][0..1])
          @t[:pay_type] = 'wechat.micro'
        else
          @t[:pay_type] = 'alipay.micro'
        end
      end
      # pr = dispatch_route_multi(curr_merchant.id, @t[:pay_type], @t[:total_fee], settle_type: @t[:settle_type] || 1)

      q = @t.slice(:pay_type, :settle_type).merge(merchant_id: curr_merchant.id)
      pr = PayRoute.where(q).sample
      
      halt_err 'no_route_err' if pr.nil?
      route_name = pr.short_class_name
      pr.pay_orders.create!(@t, PayOrder.Constget(route_name)).pay.notify(self)
    end


    # 发起银联分期预下单
    apost '/:partner_code/credit' do
      pr = dispatch_route_multi(curr_merchant.id, @req_doc[:pay_type], @req_doc[:total_fee], settle_type: @req_doc[:settle_type] || 1)
      route_name = pr.short_class_name
      #puts "route_name is #{route_name}"
      if route_name != "Unipay"
        halt_err('no_route_err')
      end
      @req_doc[:trade_state] = -10
      order = pr.pay_orders.create!(@req_doc, PayOrder.Constget(route_name))
      doc = {
          code: 0,
          msg: "Success"
      }
      data = order.doc_for_prepay
      doc.merge!(data: data)
      halt_ok doc.data_md5_sign!(curr_merchant.share_key)
    end


    # 发起银联分期确认下单
    apost '/:partner_code/credit_pay' do
      q = {
          merchant_id: @req_doc[:merchant_id],
          id: @req_doc[:trade_id],
      }.compact
      o = PayOrder.find_by!(q) rescue halt_err('order_not_exists')
      if o
        if o.trade_state != -10
          doc={
              code: 1,
              msg: "订单状态异常, 请重新下单"
          }
          halt_ok doc
        end
        o.update! @req_doc
        o.pay.notify(self)
      else
        halt_err('order_not_exists')
      end
    end


    apost '/:partner_code/pay_test' do
      data = 'hello'
      key = 'world'
      digest = OpenSSL::Digest.new('md5')

      hmac = OpenSSL::HMAC.hexdigest(digest, key, data)
      puts "hmac sign is #{hmac}"
    end

    # 查询订单
    apost '/:partner_code/query' do
      q = {
          merchant_id: @req_doc[:merchant_id],
          id: @req_doc[:trade_id],
          mch_trade_id: @req_doc[:mch_trade_id]
      }.compact
      o = PayOrder.find_by!(q) rescue halt_err('order_not_exists')
      if o
        if o.trade_state == -10
          halt_ok query_prepay_order(o)
        end
        o.query.notify(self)
      else
        halt_err('order_not_exists')
      end
    end


    def query_prepay_order(order)
      doc = {
          code: 0,
          msg: "Success"
      }
      data = order.doc_for_prepay_query
      doc.merge!(data: data)
      doc.data_md5_sign!(curr_merchant.share_key)
    end


    # 银联分期确认收货
    apost '/:partner_code/credit_confirm' do
      q = {
          merchant_id: @req_doc[:merchant_id],
          id: @req_doc[:trade_id],
          mch_trade_id: @req_doc[:mch_trade_id]
      }.compact
      o = PayOrder.find_by!(q) rescue halt_err('order_not_exists')
      if o
        if o.pay_route.channel_name != "UNIPAY"
          halt_err('order_not_exists')
        end

        if o.trade_state == 11
          halt_err(code: 50, msg: 'duplicate_confirm')
        end

        o.confirm.notify(self)
      else
        halt_err('order_not_exists')
      end
    end


    # 发送验证码
    apost '/:partner_code/sms' do
      pr = dispatch_route(curr_merchant.id, @req_doc[:pay_type], settle_type: @req_doc[:settle_type] || 1)
      route_name = pr.short_class_name
      pr.pay_orders.create(@req_doc, PayOrder.Constget(route_name)).sms.notify(self)
    end

    # 申请退款
    apost '/:partner_code/refund' do
      q = {
          merchant_id: @req_doc[:merchant_id],
          id: @req_doc[:trade_id],
          mch_trade_id: @req_doc[:mch_trade_id]
      }.compact
      o = PayOrder.find_by!(q) rescue halt_err('order_not_exists')
      t = o.refund_orders.create!(@req_doc.slice :merchant_id, :mch_refund_id, :refund_fee, :refund_reason)
      t.refund.notify(self)
    end

    # 退款查询
    apost '/:partner_code/refund_query' do
      q = {
          merchant_id: @req_doc[:merchant_id],
          mch_refund_id: @req_doc[:mch_refund_id]
      }.compact
      o = RefundOrder.find_by!(q) rescue halt_err('order_not_exists')
      if o
        o.refund_query.notify(self)
      else
        halt_err('order_not_exists')
      end
    end


    # 关闭订单
    apost '/:partner_code/order_close' do
      q = {
          merchant_id: @req_doc[:merchant_id],
          id: @req_doc[:trade_id],
          mch_trade_id: @req_doc[:mch_trade_id]
      }.compact
      o = PayOrder.find_by!(q) rescue halt_err('order_not_exists')
      o.close.notify(self)
    end

    # 撤消订单
    post '/:partner_code/order_cancel' do
      halt_ok data: [1, 2, 3], msg: 'tesing stub...'
    end

  end
end
