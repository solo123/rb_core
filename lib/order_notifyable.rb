# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module OrderNotifyable
    # o_name = pay_order|refund_order
    # def notified(o_name, posted_body)
    #   doc = {
    #     resp_body: posted_body,
    #     pay_route_id: self[:pay_route_id]
    #   }
    #   k = o_name + '_notified'
    #   d = responses.create!(doc, Response.Constget(short_class_name).Constget(k))

    #   udoc = d.uniformed
    #   if d.sign_ok? && notify_url?
    #     t = {
    #       url:          notify_url,
    #       jwt_str:      udoc.to_pooul_jwt,
    #       pay_order_id: self[:pay_order_id] || id,
    #       jwt_content:  udoc
    #     }
    #     NotifyJob.Constget(k).push!(t)
    #     TradeLog.log t[:pay_order_id], "pooul crete notify in Queue: #{self.class.name}", t
    #   end
    # end

    # 收到上游回调时，建一个response
    def receive_notified(o_name, posted_body)
      doc = {
        resp_body: posted_body,
        pay_route_id: self[:pay_route_id]
      }
      k = o_name + '_notified'
      d = responses.create!(doc, Response.Constget(short_class_name).Constget(k))
      d.uniformed
    end

    # pay_order和refund_order状态改变，从此处发通知
    def order_notified(o_name)
      k = o_name + '_notified'
      if o_name == 'pay_order'
        # 20201208 发送通知前，查询user_info
        s = self
        user_info = nil
        if s.pay_type_wechat?
          acct = s.jsminipg_pay? ? SnsAccount::Wechat.where(wx_minipg_openid: s.try(:sub_openid)).first : SnsAccount::Wechat.where(wx_mp_openid: s.try(:openid)).first
          user_info = [acct.user.try(:real_name), acct.user.try(:idcard_num)].join(',') if acct.present?
        elsif s.pay_type_alipay?
          acct = SnsAccount::Alipay.where(id: s.try(:buyer_id)).first
          user_info = [acct.user.try(:real_name), acct.user.try(:idcard_num)].join(',') if acct.present?
        end
        # pay_order的通知
        udoc = {
          code: 0,
          msg: 'success',
          data: slice(*(Response::RESPONSE_LIST + Response::PAY_ORDER_LIST + Response::NOTIFIED_LIST)).rename_keys(_id: 'trade_id') + { user_info: user_info }.compact_blank
        }
      else
        # refund_order的通知
        udoc = {
          code: 0,
          msg: 'success',
          data: slice(*(Response::RESPONSE_LIST + Response::PAY_ORDER_LIST + Response::NOTIFIED_LIST)).rename_keys(_id: 'trade_id').merge(refunds: refund_data)
        }
      end

      url = self.try(:notify_url)
      url = merchant.try(:platform_merchant).try(:merchant_config).try(:notify_url) if url.blank?
      # 是否需要明文发送
      plaintext = merchant.try(:platform_merchant).try(:merchant_config).try(:plaintext)
      if url.present?
        t = {
          url:          url,
          plaintext:    plaintext,
          jwt_str:      udoc.to_pooul_jwt,
          pay_order_id: self[:pay_order_id] || id,
          jwt_content:  udoc
        }
        NotifyJob.Constget(k).push!(t)
        TradeLog.log t[:pay_order_id], "pooul crete notify in Queue: #{self.class.name}", t
      end
    end

    # pre_order 预支付单发通知
    def pre_order_notified
      po = self.pay_orders.where(trade_state: 0).desc(:created_at).last
      s = po
      user_info = nil
      if s.pay_type_wechat?
        acct = s.jsminipg_pay? ? SnsAccount::Wechat.where(wx_minipg_openid: s.try(:sub_openid)).first : SnsAccount::Wechat.where(wx_mp_openid: s.try(:openid)).first
        user_info = [acct.user.try(:real_name), acct.user.try(:idcard_num)].join(',') if acct.present?
      elsif s.pay_type_alipay?
        acct = SnsAccount::Alipay.where(id: s.try(:buyer_id)).first
        user_info = [acct.user.try(:real_name), acct.user.try(:idcard_num)].join(',') if acct.present?
      end
      k = 'pre_order_notified'
      udoc = {
        code: 0,
        msg: 'success',
        data: po.slice(*(Response::RESPONSE_LIST + Response::PAY_ORDER_LIST + Response::NOTIFIED_LIST))
          .rename_keys(_id: 'trade_id').merge({ mch_pre_id: mch_pre_id, user_info: user_info }.compact_blank)
      }
      # 是否需要明文发送
      plaintext = merchant.try(:platform_merchant).try(:merchant_config).try(:plaintext)

      if notify_url?
        t = {
          url:          notify_url,
          plaintext:    plaintext,
          jwt_str:      udoc.to_pooul_jwt,
          pre_order_id: id,
          jwt_content:  udoc
        }
        NotifyJob.Constget(k).push!(t)
      end
    end

    def credit_order_notified
      k = 'credit_order_notified'
      udoc = {
        code: 0,
        msg: 'success',
        data: self.slice(:_id, :merchant_id, :total_fee, :repay_fee, :reduct_fee, :status, :start_at, :expire_at, :body, :platform_merchant_id).rename_keys(_id: 'credit_order_id')
      }
      # 是否需要明文发送
      plaintext = merchant.try(:platform_merchant).try(:merchant_config).try(:plaintext)

      if self.try(:notify_url).present?
        t = {
          url:             notify_url,
          plaintext:       plaintext,
          jwt_str:         udoc.to_pooul_jwt,
          credit_order_id: id,
          jwt_content:     udoc
        }
        NotifyJob.Constget(k).push!(t)
      end
    end

    def single_order_notified
      k = 'single_order_notified'
      udoc = {
        code: 0,
        msg: 'success',
        data: self.slice(:_id, :merchant_id, :total_fee, :order_at, :mch_single_id, :pay_status, :platform_merchant_id).rename_keys(_id: 'single_order_id')
      }
      # 是否需要明文发送
      plaintext = merchant.try(:platform_merchant).try(:merchant_config).try(:plaintext)

      if self.try(:notify_url).present?
        t = {
          url:             notify_url,
          plaintext:       plaintext,
          jwt_str:         udoc.to_pooul_jwt,
          single_order_id: id,
          jwt_content:     udoc
        }
        NotifyJob.Constget(k).push!(t)
      end
    end

    def withdraw_notified
      k = 'withdraw_notified'
      udoc = {
        code: 0,
        msg: 'success',
        data: self.slice(:_id, :withdraw_type, :merchant_id, :amount, :trade_fee, :mch_withdraw_id, :status, :voucher, :remarks, :platform_merchant_id).rename_keys(_id: 'withdraw_id')
      }
      # 是否需要明文发送
      plaintext = merchant.try(:platform_merchant).try(:merchant_config).try(:plaintext)

      if self.try(:notify_url).present?
        t = {
          url:             notify_url,
          plaintext:       plaintext,
          jwt_str:         udoc.to_pooul_jwt,
          withdraw_id:     id,
          jwt_content:     udoc
        }
        NotifyJob.Constget(k).push!(t)
      end
    end

    # review: content-type是否需要设定？
    def notify_ack
      '<xml><return_code>SUCCESS</return_code></xml>'
    end

  end
end
