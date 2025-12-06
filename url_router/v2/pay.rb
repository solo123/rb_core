# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  InternalRsaPublicKey = OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA5KAE3QtbvjBcgMdf6B37
      hh0JiXEo9nIF+fVmxXjFCUGgnDrt9J0AX75NwX27cBH+c2LjGr9x85XlMbJsvtIp
      6spcbEixAJyoL0vhBxKTZDoBl4e/rc/g7R6yNvjJSw30UYbh0aEl7Ya06sVyINGl
      RcvvVDb87Vm83wVSYKj2o2wR+AMSG7RRpVRKC6Edc45sRO3xaYW19p3CpE2ThBTe
      F0/Ku/fV3eX1qWp4NYN+uBZ9ebyXhE524H2UZoZkZdz9gSarOMmlJOBoMLenf7Xh
      pd2SduNk3/4ea/UfLqoKUh3a9yng0efrWkfeZM+0cUioZqdztbN1TJSTWZAoubYd
      JQIDAQAB
      -----END PUBLIC KEY-----
  rsa_key

  class Url_V2_Pay < AppBase

    before do
      @nojwt = params.key?(:nojwt)# && MyEnv.development? #仅用于调试阶段

      @m = Merchant.enabled.find params[:merchant_id]
      @t = @nojwt ? get_body_json! : JSON::JWT.decode(get_body_raw, params.key?(:internal) ? InternalRsaPublicKey : @m.get_public_key)
      @t.merge!(merchant_id: @m.id)

      on_finish do |code_key = 'success', opts: {}|
        halt_ok code_key, opts.merge(jwt: true, nojwt: @nojwt)
      end
    end

    apost '/quickpay_token' do
      if PlatformMerchant === @m
        halt_err :platform_merchant_pay_not_allowed
      elsif @t[:pay_type]['quickpay'].blank?
        halt_err :pay_type_err
      else
        q = @t.slice(:pay_type, :merchant_id)
        pr = PayRoute.enabled.where(q).sample
        if pr.nil? && @m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
          # q[:merchant_id] = @m[:platform_merchant_id]
          # pr = PayRoute.enabled.where(q).sample
          pr = @m.internal_pay_routes(@t[:pay_type])
        end
        if pr.nil?
          halt_err :no_route_err
        else
          @t[:nonce_str] ||= nonce_str
          #商户的结算费率的获取
          if pr.slice(:settle_rate)[:settle_rate].blank?
            halt_err :no_rate
          else
            @t.merge! pr.slice(:settle_rate)

            @t[:sub_mch_id] = pr[:channel_mch_id]
            @t[:platform_merchant_id] = @m[:platform_merchant_id]

            o = pr.pay_orders.create!(@t, PayOrder.Constget(pr.short_class_name))
            TradeLog.log o.id, "merchant --> pooul quickpay_token:", @t
            if o.sync_req
              # 需要使用同步的方式
              opts = o.quickpay_token(@t.slice(:expired_date, :cvv2))
              halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
            else
              o.quickpay_token.notify(self)
            end
          end
        end
      end
    end

    #发起支付
    # 参数名 pay_type
    # 微信扫码支付 wechat.scan
    # 微信公众号支付-原生 wechat.jsapi
    # 微信公众号支付-跳转 wechat.jsurl
    # 微信WAP支付 wechat.wap
    # 微信APP支付 wechat.app
    # 支付宝正扫 alipay.scan
    # 支付宝服务窗支付 alipay.jsapi
    # 支付宝WAP支付 alipay.wap
    # 支付宝APP支付 alipay.app
    # common.micro 支付宝/微信反扫
    apost '/?' do
      if PlatformMerchant === @m
        halt_err :platform_merchant_pay_not_allowed
      else
        if @t[:pay_type] == 'common.micro'
          # auth_code， 用户展示出来的条码/二维码 bar_code
          @t[:pay_type] = @t[:auth_code].first(2).in?('10'..'15') ? 'wechat.micro' : 'alipay.micro'
        end
        if @t[:pay_route_id]
          pr = PayRoute.enabled.where(merchant_id: @m.id, _id: @t[:pay_route_id]).first
          pr = nil unless pr.present? && pr.merchant_id.in?([@m.id, @m[:platform_merchant_id]])
        else
          q = @t.slice(:pay_type, :merchant_id)
          pr = PayRoute.enabled.where(q).sample
          if pr.nil? && @m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
            # q[:merchant_id] = @m[:platform_merchant_id]
            # pr = PayRoute.enabled.where(q).sample
            pr = @m.internal_pay_routes(@t[:pay_type])
          end
        end

        if pr.nil?
          halt_err :no_route_err
        else
          @t[:nonce_str] ||= nonce_str
          #商户的结算费率的获取
          # if pr.slice(:settle_rate)[:settle_rate].blank?
          if !(pr[:settle_rate].present? || (@t[:pay_type].in?(['gateway.b2b', 'web.transfer']) && pr[:single_trade_fee].present?))
            halt_err :no_rate
          else
            @t.merge! pr.slice(:settle_rate)

            @t[:sub_mch_id] = pr[:channel_mch_id]
            @t[:platform_merchant_id] = @m[:platform_merchant_id]

            # 20220107 中投分账外部，外收时，有传trade_fee。此时要校验，避免乱传，因为这种路由手续费是我们代收，如果不对我们要补
            if pr[:_type] == 'Ns::PayRoute::Ztfzout' && pr[:is_out_fee] && @t.key?(:trade_fee)
              if @t[:pay_type].in?(['gateway.b2b', 'web.transfer'])
                app_raise :trade_fee_err if @t[:trade_fee] != pr[:single_trade_fee]
              else
                app_raise :trade_fee_err if @t[:trade_fee] != calc_trade_fee(@t[:settle_fee], @t[:settle_rate])
              end
            end

            # 20201105 如果是网关b2b，则按单笔算
            @t[:trade_fee] = pr[:single_trade_fee] if @t[:pay_type].in?(['gateway.b2b', 'web.transfer'])
            # 20210527 如果是广州结算中心的代扣，则按单笔算
            @t[:trade_fee] = pr[:single_trade_fee] if pr._type == 'Ns::PayRoute::Gzjszx' && @t[:pay_type] == 'inward.collection'

            # 20220107 中投分账外部，外收时，有传settle_fee，此时要校验，避免乱传，因为这种路由手续费是我们代收，如果不对我们要补
            if pr[:_type] == 'Ns::PayRoute::Ztfzout' && pr[:is_out_fee] && @t.key?(:settle_fee)
              app_raise :settle_fee_err if @t[:total_fee] != @t[:settle_fee] + @t[:trade_fee]
            end

            if @t[:pay_type]['quickpay'].present?
              o = PayOrder.find(@t[:trade_id])
              o.update!(mobile_code: @t[:mobile_code])
            else
              o = pr.pay_orders.create!(@t, PayOrder.Constget(pr.short_class_name))
            end
            TradeLog.log o.id, "merchant --> pooul pay:", @t
            if o.jsurl_pay?
              opts = {
                data: { pay_url: "#{ MyEnv.config[:mch_domain_url] }/mobile/jsurl_pay?merchant_id=#{ o.merchant_id }&trade_id=#{ o.id }" }
              }
              halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
            elsif o.sync_req || o.gateway_pay? || o.web_transfer?
              # 需要使用同步的方式
              opts = o.pay
              halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
            else
              o.pay.notify(self)
            end
          end
        end
      end
    end

    # 预支付
    post '/pre_order' do
      halt_err :platform_merchant_pay_not_allowed if PlatformMerchant === @m

      @t[:platform_merchant_id] = @m[:platform_merchant_id]
      @t[:time_expire] ||= 24.hours.from_now
      # 去除body中的空格
      @t[:body].strip!

      preo = PreOrder.create!(@t)
      halt_ok 'success', { data: preo.pre_msg }.merge(jwt: true, nojwt: @nojwt)
    end

    # 预支付关闭
    post '/pre_order_close' do
      qdoc = {
        merchant_id: @t[:merchant_id],
        id: @t[:pre_order_id],
        mch_pre_id: @t[:mch_pre_id]
      }.compact_blank
      preo = PreOrder.find_by(qdoc)

      if preo.reload.pre_state == -1
        preo.update(pre_state: 3)
        halt_ok 'success', { jwt: true, nojwt: @nojwt }
      else
        halt_err :pre_state_err, { jwt: true, nojwt: @nojwt }
      end
    end

    # 查询预支付的订单详情
    post '/pre_order_detail' do
      qdoc = {
        merchant_id: @t[:merchant_id],
        id: @t[:pre_order_id],
        mch_pre_id: @t[:mch_pre_id]
      }.compact_blank
      preo = PreOrder.find_by(qdoc)

      data = preo.merge({
        pay_orders: preo.pay_orders.map do |po|
          {
            mch_trade_id: po.mch_trade_id
          }
        end
      })
      halt_ok 'success', { data: data }.merge(jwt: true, nojwt: @nojwt)
    end

    # 查询预支付的订单详情，不带pay_orders
    post '/pre_order_single_detail' do
      qdoc = {
        merchant_id: @t[:merchant_id],
        id: @t[:pre_order_id],
        mch_pre_id: @t[:mch_pre_id]
      }.compact_blank
      preo = PreOrder.find_by(qdoc)

      halt_ok 'success', { data: preo }.merge(jwt: true, nojwt: @nojwt)
    end

    # 预支付确认付款
    apost '/confirm_pay' do
      # 预生成时已经判断，所以这里不判断也没关系，只要找得到pre_order就可以
      # halt_err :platform_merchant_pay_not_allowed if PlatformMerchant === @m
      preo = PreOrder.find(@t[:pre_order_id])
      if preo.cannot_pay?
        halt_err :pre_order_cannot_pay
      else
        doc = preo.except(:created_at, :updated_at, :time_expire, :mch_pre_id, :notify_url)
          .rename_keys(_id: 'pre_order_id').merge({ mch_trade_id: preo.mch_trade_id_for_pay })
        doc[:time_expire] = preo[:time_expire] if preo[:time_expire_sync]
        doc[:mch_trade_id] = @t[:mch_trade_id] if @t[:mch_trade_id].present?
        doc[:front_callback_url] = @t[:front_callback_url] if @t[:front_callback_url].present?
        if @t[:type] == 'wechat'
          doc[:pay_type] = @t[:pay_type] || 'wechat.jsapi'
          @t[:openid].present? ? doc.merge!(@t.slice(:openid)) : doc.merge!(@t.slice(:sub_appid, :sub_openid))
        else
          doc[:pay_type] = @t[:pay_type] || 'alipay.scan'
          doc.merge!(@t[:buyer_id].present? ? @t.slice(:buyer_id) : @t.slice(:sub_appid, :sub_openid))
        end

        if @t[:pay_route_id]
          pr = PayRoute.enabled.where(_id: @t[:pay_route_id]).first
          pr = nil unless pr.present? && pr.merchant_id.in?([@m.id, @m[:platform_merchant_id]])
        else
          q = doc.slice(:pay_type, :merchant_id)
          pr = PayRoute.enabled.where(q).sample
          if pr.nil? && @m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
            # q[:merchant_id] = @m[:platform_merchant_id]
            # pr = PayRoute.enabled.where(q).sample
            pr = @m.internal_pay_routes(doc[:pay_type])
          end
        end

        if pr.nil?
          halt_err :no_route_err
        else
          doc[:nonce_str] = nonce_str
          #商户的结算费率的获取
          if pr.slice(:settle_rate)[:settle_rate].blank?
            halt_err :no_rate
          else
            doc.merge! pr.slice(:settle_rate)

            doc[:sub_mch_id] = pr[:channel_mch_id]
            doc[:platform_merchant_id] = @m[:platform_merchant_id]
            # 20190605 add 外扣手续费的时候，需要根据total_fee和settle_rate重新整合total_fee, trade_fee, settle_fee
            if pr[:is_out_fee]
              doc[:trade_fee] = calc_trade_fee(doc[:total_fee], doc[:settle_rate])
              doc[:settle_fee] = doc[:total_fee]
              doc[:total_fee] = doc[:total_fee] + doc[:trade_fee]
            end

            o = pr.pay_orders.create!(doc, PayOrder.Constget(pr.short_class_name))
            preo.update(pre_state: 6) if preo.reload.pre_state == -1
            TradeLog.log o.id, "merchant --> pooul pay:", doc
            if o.sync_req
              # 需要使用同步的方式
              opts = o.pay
              halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
            else
              o.pay.notify(self)
            end
          end
        end
      end
    end

    def comm_qdoc
      {
        merchant_id: @t[:merchant_id],
        id: @t[:trade_id],
        mch_trade_id: @t[:mch_trade_id]
      }.compact_blank
    end

    # 再次支付
    post '/again_pay' do
      o = PayOrder.find_by(comm_qdoc)
      halt_err :pay_type_err unless o.pay_type == 'snb.balance'
      halt_err :trade_state_err unless o.trade_state.in?([-1, 6])
      halt_err :order_overtime unless o.created_at.strftime('%F') == Time.current.strftime('%F')
      d = AppLock.mutex('AgainPay/%s' % o.id) do
        TradeLog.log o.id, "merchant --> pooul pay:", @t
        # 需要使用同步的方式
        o.pay
      end
      halt_err :again_pay_mutex if d.nil?
      opts = d
      halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
    end

    # 获取支付链接
    apost '/link' do
      o = PayOrder.find_by(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul link:", @t

      opts = o.pay_link
      if opts.class == Hash
        halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
      else
        opts.notify(self)
      end
    end

    # 查询订单
    apost '/query' do
      o = PayOrder.find_by(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul query:", @t

      if o.trade_state == -10 #现金分期相关
        halt_ok query_prepay_order(o)
      else
        opts = o.pay_query
        if opts.class == Hash
          halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
        else
          opts.notify(self)
        end
        # if o.sync_req
        #   # 需要使用同步的方式
        #   opts = o.pay_query
        #   halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
        # else
        #   o.pay_query.notify(self)
        # end
      end
    # rescue
    #   halt_err :order_not_exists
    end

    # 申请退款
    apost '/refund' do
      # app_raise :mch_refund_id_empty if @t[:mch_refund_id].blank?
      o = PayOrder.find_by!(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul refund:", @t
      k = RefundOrder.Constget(o.short_class_name)
      @t.merge! o.slice(:pay_route_id, :pay_type)
      ro = o.refund_orders.create!(@t, k)
      if o.sync_req
        # 需要使用同步的方式
        opts = o.refund(refund_order: ro)
        halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
      else
        o.refund(refund_order: ro).notify(self)
      end
    # rescue
    #   raise
    end

    # 退款查询
    apost '/refund_query' do
      q  = {
        merchant_id:   @t[:merchant_id],
        mch_refund_id: @t[:mch_refund_id]
      }
      ro = RefundOrder.find_by(q)
      TradeLog.log ro[:pay_order_id], "merchant --> pooul refund_query:", @t
      if ro.pay_order.sync_req
        # 需要使用同步的方式
        opts = ro.pay_order.refund_query(refund_order: ro)
        halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
      else
        ro.pay_order.refund_query(refund_order: ro).notify(self)
      end
    # rescue
    #   halt_err :order_not_exists
    end

    # 关闭订单
    apost '/close' do
      o = PayOrder.find_by!(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul close_order:", @t
      if o.sync_req
        # 需要使用同步的方式
        opts = o.pay_close
        halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
      else
        o.pay_close.notify(self)
      end
    # rescue
    #   halt_err :order_not_exists
    end

    # 撤消订单
    apost '/reverse' do
      o = PayOrder.find_by!(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul reverse_order:", @t
      o.pay_reverse.notify(self)
    # rescue
    #   halt_err :order_not_exists
    end

    # 核销订单
    apost '/writeoff' do
      o = PayOrder.find_by!(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul writeoff_order:", @t
      o.writeoff.notify(self)
    # rescue
    #   halt_err :order_not_exists
    end

    # pos机刷卡支付初始化
    post '/bank_card/init' do
      halt_err :platform_merchant_pay_not_allowed if PlatformMerchant === @m

      mid = @t[:merchant_id]
      q = { merchant_id: mid, pay_type: 'bank_card.init' }
      pr = PayRoute.enabled.where(q).sample
      if pr.nil? && @m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
        # q[:merchant_id] = @m[:platform_merchant_id]
        # pr = PayRoute.enabled.where(q).sample
        pr = @m.internal_pay_routes('bank_card.init')
      end

      halt_err :no_route_err if pr.nil?

      @t[:pay_type] = 'bank_card.init'
      @t[:nonce_str] ||= nonce_str
      @t[:platform_merchant_id] = @m[:platform_merchant_id]
      @t[:trade_state] = 6
      # 商户的结算费率的获取，不用取也没关系，bank_card.init默认是0
      # @t.merge! @m.pay_rates(@t[:pay_type])
      # @t[:settle_status] = false # 不用结算，易票联那边会通知后端，此时会带上支付方式，到时更新费率

      o = pr.pay_orders.create!(@t, PayOrder.Constget(pr.short_class_name))
      # o = PayOrder::BankCard.create!(@t)
      TradeLog.log o.id, "merchant --> pooul pay:", @t
      data = {
        trade_id: o.id,
        total_fee: o.total_fee,
        mid: @m.id,
        merid: pr.basic_info[:channel_mch_id],
      }
      if o.royalty_params.present?
        data.merge!({
          royalties: o.royalty_params.map{ |r| r.is_originator ? nil : r.slice(:trans_in, :up_merid, :royalty_fee) }.compact,
        })
      end

      halt_ok data: data
    end

    # pos机刷卡支付撤销初始化
    post '/bank_card/revoke_init' do
      o = PayOrder.find_by!(comm_qdoc)
      halt_err :forbidden unless o.trade_state == 0 && o.bank_card?
      TradeLog.log o.id, "merchant --> pooul revoke init:", @t
      refund_doc = o.slice(:pay_route_id, :pay_type, :merchant_id).merge({
        mch_refund_id: nonce_str,
        refund_fee: @t[:refund_fee],
        refund_status: 1
      })
      ro = o.refund_orders.create!(refund_doc, RefundOrder.Constget(o.short_class_name))
      halt_ok data: {
        refund_order_id: ro.id,
        refund_fee: ro.refund_fee
      }
    end

    # pos机刷卡支付消费
    post '/bank_card/consume' do
      o = PayOrder.find(@t[:trade_id])
      halt_err :forbidden unless o.trade_state.in?([0, 6]) && o.bank_card?
      TradeLog.log o.id, "merchant --> pooul consume:", @t
      # doc = { consume_data: @t }
      # if @t[:resultCode] == 0
      #   doc.merge!({
      #     trade_state: 0,
      #     pay_type: @t[:pay_type],
      #     spbill_create_ip: @t[:spbill_create_ip],
      #     total_fee: @t[:total_fee],
      #     trade_at: Time.parse(@t[:trade_at]).to_i
      #   })
      # end
      m = o.merchant
      q = { merchant_id: m.id, pay_type: @t[:pay_type] }
      pr = PayRoute.enabled.where(q).sample
      if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
        q[:merchant_id] = m[:platform_merchant_id]
        pr = PayRoute.enabled.where(q).sample
      end
      halt_err :no_route_err if pr.nil?
      halt_err :no_rate if pr[:settle_rate].blank?
      settle_rate = pr[:settle_rate]
      trade_fee = calc_trade_fee(o.total_fee, settle_rate)
      if @t[:pay_type] == 'bank_card.deposit' # 如果储蓄卡刷卡，有封顶手续费
        trade_fee = pr[:top_fee].to_i if trade_fee > pr[:top_fee].to_i
      end
      settle_fee = o.total_fee - trade_fee
      doc = {
        trade_state: 0,
        pay_type: @t[:pay_type],
        pay_route_id: pr.id,
        ch_trade_id: @t[:ch_trade_id],
        settle_rate: settle_rate,
        trade_fee: trade_fee,
        settle_fee: settle_fee,
        user_info: @t[:user_info]
      }.compact
      to = TradeOrder.where(biz_id: o.id).first
      to.update!(doc.slice(:pay_type, :settle_rate, :trade_fee, :settle_fee, :user_info)) if to.present?
      o.update!(doc)
      halt_ok
    end

    # pos机刷卡支付撤销
    post '/bank_card/revoke' do
      o = PayOrder.find(@t[:trade_id])
      ro = RefundOrder.find(@t[:refund_id])
      halt_err :forbidden unless o.trade_state == 0 && o.bank_card?
      TradeLog.log o.id, "merchant --> pooul revoke:", @t
      # doc = { revoke_data: @t }
      # if @t[:resultCode] == 0
      #   refund_doc = o.slice(:pay_route_id, :pay_type, :merchant_id).merge({
      #     mch_refund_id: nonce_str,
      #     refund_fee: @t[:amount],
      #     refund_status: 0
      #   })
      #   ro = o.refund_orders.create!(refund_doc, RefundOrder.Constget(o.short_class_name))
      #   doc.merge!({
      #     trade_state: 1,
      #     refund_fee: @t[:amount],
      #     updated_at: Time.parse(@t[:transDate] + ' ' + @t[:transTime]).to_i
      #   })
      # end
      refund_fee = ro.refund_fee
      o.update!({ trade_state: 1, refund_fee: refund_fee })
      CurrentSummary.sum(o, refund_fee)
      ro.update!({ refund_status: 0, ch_refund_id: @t[:ch_refund_id] })
      halt_ok
    end

    # pos机刷卡支付退货
    # post '/bank_card/refund' do
    #   o = PayOrder.find(@t[:transId])
    #   TradeLog.log o.id, "merchant --> pooul refund:", @t
    #   doc = { refund_data: @t }
    #   if @t[:resultCode] == 0
    #     refund_doc = o.slice(:pay_route_id, :pay_type, :merchant_id).merge({
    #       mch_refund_id: nonce_str,
    #       refund_fee: @t[:amount],
    #       refund_status: 0
    #     })
    #     ro = o.refund_orders.create!(refund_doc, RefundOrder.Constget(o.short_class_name))
    #     doc.merge!({
    #       trade_state: 1,
    #       refund_fee: @t[:amount],
    #       updated_at: Time.parse(@t[:transDate] + ' ' + @t[:transTime]).to_i
    #     })
    #   end
    #   o.update(doc)
    #   halt_ok
    # end

    # 广州结算中心代扣签约
    post '/gzjszx_apply' do
      if PlatformMerchant === @m
        halt_err :not_tenant
      else
        # 查询平台是否有代收路由
        q = { pay_type: 'inward.collection', merchant_id: @m.platform_merchant_id }
        pr = PayRoute.enabled.where(q).sample
        if pr.nil?
          halt_err :no_route_err
        else
          bc = BankCard.where(merchant_id: @m.id).find(@t[:bank_card_id])
          content = pr.gzjszx_apply(bc)
          if content[:code] == 0
            opts = { code: 0, msg: 'success', data: content[:trade_no] }
          else
            opts = { code: 600, msg: content[:msg] }
          end
          halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
        end
      end
    end

    # 代收单笔签约
    post '/single_apply' do
      if PlatformMerchant === @m
        halt_err :not_tenant
      else
        # 查询平台是否有代收路由
        q = { pay_type: 'inward.collection', merchant_id: @m.platform_merchant_id }
        pr = PayRoute.enabled.where(q).sample
        if pr.nil?
          halt_err :no_route_err
        else
          bc = BankCard.where(merchant_id: @m.id).find(@t[:bank_card_id])
          content = pr.single_apply(bc)
          if content[:business_code] == 'E_0000' && content[:business_status] == '1'
            opts = { code: 0, msg: content[:business_msg], data: content[:trade_no] }
          else
            opts = { code: 600, msg: content[:business_msg] }
          end
          halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
        end
      end
    end

    # 代收单笔签约短信验证
    post '/single_sms_confirm' do
      if PlatformMerchant === @m
        halt_err :not_tenant
      else
        # 查询平台是否有代收路由
        q = { pay_type: 'inward.collection', merchant_id: @m.platform_merchant_id }
        pr = PayRoute.enabled.where(q).sample
        if pr.nil?
          halt_err :no_route_err
        else
          bc = BankCard.where(merchant_id: @m.id).find(@t[:bank_card_id])
          content = pr.single_sms_confirm(bc, @t[:trade_no], @t[:code])
          if content[:business_code] == 'E_0000' && content[:business_status] == '1'
            opts = { code: 0, msg: content[:business_msg] }
          else
            opts = { code: 600, msg: content[:business_msg] }
          end
          halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
        end
      end
    end

    # trade_id: '订单号',
    # 查询订单的pay_info信息，用于自己封装的jsurl
    apost '/jsurl_confirm_pay' do
      o = PayOrder.find_by(comm_qdoc)
      halt_err :trade_state_err if !o.trade_state.in?([-1, 6])
      o.update!(@t.slice(:openid, :sub_appid, :sub_openid))
      # halt_ok data: o.slice(:pay_info)
      if o.sync_req
        opts = o.pay
        halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
      else
        o.pay.notify(self)
      end
    end

    # "mch_trade_id": "alextest.scan.113",
    # "total_fee": 221, 
    # "spbill_create_ip": "127.0.0.1",
    # "notify_url": "https://md.pooul.com/v2_test/notify",
    # "body": "Alex Test Scan",
    # "device_info": "alex device",
    # "op_user_id": "301",
    # "attach": "Alex attach",
    # "redirect_type": "h5",
    # "redirect_path": "https://www.example.com",
    # "time_expire": 1600989231
    # 获取收银台url
    post '/cashier_url' do
      halt_err :platform_merchant_pay_not_allowed if PlatformMerchant === @m

      @t[:nonce_str] ||= nonce_str
      @t[:time_expire] ||= 15.minutes.after
      @t[:platform_merchant_id] = @m[:platform_merchant_id]
      # 去除body中的空格
      @t[:body].strip!
      # 定死pay_type
      @t[:pay_type] = 'cashier.init'

      po = PayOrder::Cashier.create!(@t)
      halt_ok 'success', { data: po.cashier_url }.merge(jwt: true, nojwt: @nojwt)
    end

    # trade_id: '订单号',
    # 查询订单的redirect_type和redirect_path
    post '/query_redirect_info' do
      o = PayOrder.find_by(comm_qdoc)
      halt_ok data: o.slice(:redirect_type, :redirect_path, :time_expire)
    end

    # trade_id: '订单号',
    # pay_type: 'quickpay.deposit',
    # account_num: '卡号',
    # account_name: '户名',
    # idcard_num: '身份证号',
    # mobile: '手机号',
    # expired_date: '信用卡必传，信用卡有效期限',
    # cvv2: '信用卡必传，卡背面三位数',
    # 收银台快捷验证码
    apost '/cashier_quickpay_token' do
      o = PayOrder.find(@t[:trade_id])
      if o.time_expire.to_i < Time.current.to_i
        o.update(trade_state: 3)
        halt_err :pay_order_expired
      else
        if !o.trade_state.in?([-1, 6])
          halt_err :trade_state_err
        else
          if @t[:pay_type]['quickpay'].blank?
            halt_err :pay_type_err
          else
            if @t[:pay_route_id]
              pr = PayRoute.enabled.where(merchant_id: @m.id, _id: @t[:pay_route_id]).first
              pr = nil unless pr.present? && pr.merchant_id.in?([@m.id, @m[:platform_merchant_id]])
            else
              q = @t.slice(:pay_type, :merchant_id)
              pr = PayRoute.enabled.where(q).sample
              if pr.nil? && @m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
                # q[:merchant_id] = @m[:platform_merchant_id]
                # pr = PayRoute.enabled.where(q).sample
                pr = @m.internal_pay_routes(@t[:pay_type])
              end
            end
            if pr.nil?
              halt_err :no_route_err
            else
              # 商户结算费率的获取
              if pr[:settle_rate].blank?
                halt_err :no_rate
              else
                settle_rate = pr[:settle_rate]
                @t[:trade_fee] = calc_trade_fee(o.total_fee, settle_rate)
                @t[:settle_fee] = o.total_fee - @t[:trade_fee]
                doc = {
                  _type: PayOrder.Constget(pr.short_class_name),
                  pay_route_id: pr.id,
                  settle_rate: settle_rate,
                  trade_fee: @t[:trade_fee],
                  settle_fee: @t[:settle_fee],
                } + @t.slice(:account_num, :account_name, :idcard_num, :mobile, :expired_date, :cvv2) + pr.slice(:settle_method, :manually_settle)
                if pr[:is_out_fee]
                  out_total_fee = o[:out_total_fee].blank? ? o[:total_fee] : o[:out_total_fee]
                  doc[:out_total_fee] = out_total_fee
                  doc[:trade_fee] = calc_trade_fee(doc[:out_total_fee], settle_rate)
                  doc[:settle_fee] = doc[:out_total_fee]
                  doc[:total_fee] = doc[:out_total_fee] + doc[:trade_fee]
                end
                o.update!(doc)
                o = PayOrder.find(@t[:trade_id]) # reload也不行，重新从数据库拉才能更新class
                o.update!({ pay_type: @t[:pay_type] })

                TradeLog.log o.id, "merchant --> pooul quickpay_token:", @t
                if o.sync_req
                  # 需要使用同步的方式
                  opts = o.quickpay_token(@t.slice(:expired_date, :cvv2))
                  halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
                else
                  o.quickpay_token.notify(self)
                end
              end
            end
          end
        end
      end
    end

    # trade_id: '订单号',
    # pay_type: 'wecaht.jsapi alipay.scan quickpay.deposit 等等',
    # auth_code: '反扫二维码对应code',
    # mobile_code: '快捷手机验证码',
    # 收银台支付环节
    apost '/cashier_pay' do
      o = PayOrder.find(@t[:trade_id])
      if o.time_expire.to_i < Time.current.to_i
        o.update(trade_state: 3)
        halt_err :pay_order_expired
      else
        if (@t[:pay_type]['quickpay'].present? && o.trade_state != 6) || (@t[:pay_type]['quickpay'].blank? && !o.trade_state.in?([-1, 6]))
          halt_err :trade_state_err
        else
          if @t[:pay_type] == 'common.micro'
            # auth_code， 用户展示出来的条码/二维码 bar_code
            @t[:pay_type] = @t[:auth_code].first(2).in?('10'..'15') ? 'wechat.micro' : 'alipay.micro'
          end
          if @t[:pay_route_id]
            pr = PayRoute.enabled.where(merchant_id: @m.id, _id: @t[:pay_route_id]).first
            pr = nil unless pr.present? && pr.merchant_id.in?([@m.id, @m[:platform_merchant_id]])
          else
            q = @t.slice(:pay_type, :merchant_id)
            pr = PayRoute.enabled.where(q).sample
            if pr.nil? && @m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
              # q[:merchant_id] = @m[:platform_merchant_id]
              # pr = PayRoute.enabled.where(q).sample
              pr = @m.internal_pay_routes(@t[:pay_type])
            end
          end

          if pr.nil?
            halt_err :no_route_err
          else
            # 商户结算费率的获取
            # if pr[:settle_rate].blank?
            if !(pr[:settle_rate].present? || (@t[:pay_type] == 'gateway.b2b' && pr[:single_trade_fee].present?))
              halt_err :no_rate
            else
              if @t[:pay_type]['quickpay'].present?
                o.update!(mobile_code: @t[:mobile_code])
              else
                settle_rate = pr[:settle_rate]
                @t[:trade_fee] = calc_trade_fee(o.total_fee, settle_rate) if @t[:trade_fee].blank?
                # 20201105 如果是网关b2b，则按单笔算
                @t[:trade_fee] = pr[:single_trade_fee] if @t[:pay_type] == 'gateway.b2b'
                @t[:settle_fee] = o.total_fee - @t[:trade_fee] if @t[:settle_fee].blank?
                doc = {
                  _type: PayOrder.Constget(pr.short_class_name),
                  pay_route_id: pr.id,
                  settle_rate: settle_rate,
                  trade_fee: @t[:trade_fee],
                  settle_fee: @t[:settle_fee],
                } + pr.slice(:settle_method, :manually_settle) + @t.slice(:returl)
                if pr[:is_out_fee]
                  out_total_fee = o[:out_total_fee].blank? ? o[:total_fee] : o[:out_total_fee]
                  doc[:out_total_fee] = out_total_fee
                  doc[:trade_fee] = calc_trade_fee(doc[:out_total_fee], settle_rate)
                  # 20201105 如果是网关b2b，则按单笔算
                  doc[:trade_fee] = pr[:single_trade_fee] if @t[:pay_type] == 'gateway.b2b'
                  doc[:settle_fee] = doc[:out_total_fee]
                  doc[:total_fee] = doc[:out_total_fee] + doc[:trade_fee]
                end
                o.update!(doc)
                o = PayOrder.find(@t[:trade_id]) # reload也不行，重新从数据库拉才能更新class
                o.update!({ pay_type: @t[:pay_type], updated_at: Time.current })
              end
              TradeLog.log o.id, "merchant --> pooul pay:", @t
              if o.jsurl_pay?
                opts = {
                  data: { pay_url: "#{ MyEnv.config[:mch_domain_url] }/mobile/jsurl_pay?merchant_id=#{ o.merchant_id }&trade_id=#{ o.id }" }
                }
                halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
              elsif o.sync_req || o.gateway_pay?
                # 需要使用同步的方式
                opts = o.pay
                halt_ok 'success', opts.merge(jwt: true, nojwt: @nojwt)
              else
                o.pay.notify(self)
              end
            end
          end
        end
      end
    end

  end
end
