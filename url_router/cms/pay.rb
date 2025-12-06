#frozen_string_literal: true

module Ns
  class Url_Cms_Pay < AppBase

    before do
      login_required!

      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])

      @m = Merchant.enabled.find params[:merchant_id]
      @t.merge!(merchant_id: @m.id)

      on_finish do |code_key = 'success', opts: {}|
        halt_ok code_key, opts
      end
    end

    def comm_qdoc
      {
        merchant_id: @t[:merchant_id],
        id: @t[:trade_id],
        mch_trade_id: @t[:mch_trade_id]
      }.compact_blank
    end

    # 退款，走权限验证
    apost '/refund' do
      if privs_required params[:merchant_id], 'Pay/refund'
        o = PayOrder.find_by!(comm_qdoc)
        TradeLog.log o.id, "merchant --> pooul refund:", @t
        k = RefundOrder.Constget(o.short_class_name)
        @t.merge! o.slice(:pay_route_id, :pay_type)
        ro = o.refund_orders.create!(@t, k)
        if o.sync_req
          # 需要使用同步的方式
          opts = o.refund(refund_order: ro)
          halt_ok 'success', opts
        else
          o.refund(refund_order: ro).notify(self)
        end
      else
        halt_err "privs require: Pay/refund"
      end
    end

    # 申请退款授权
    post '/apply_refund' do
      ex = @t.extract!(:user_id, :priv)
      user_id = ex[:user_id]
      priv = ex[:priv]
      halt_err :user_invalid unless @m.notice_users(priv).pluck(:_id).include?(user_id)

      o = PayOrder.find_by!(comm_qdoc)
      TradeLog.log o.id, "merchant --> pooul refund:", @t
      k = RefundOrder.Constget(o.short_class_name)
      @t.merge! o.slice(:pay_route_id, :pay_type)
      ro = o.refund_orders.create!(@t, k)

      doc = {
        merchant_id: @m.id,
        platform_merchant_id: @m.platform_merchant_id,
        applicant_id: curr_uid,
        recipient_id: user_id
      }.merge!(o.slice(:_id, :total_fee, :pay_type, :updated_at).rename_keys(_id: :pay_order_id, updated_at: :tran_at))
        .merge(ro.slice(:_id, :refund_fee, :refund_desc).rename_keys(_id: :refund_order_id))
      oa = OperAuth::Refund.create(doc)
      Job::RefundNotice.make_job!(oper_auth_id: oa.id)
      halt_ok
    end

    # 授权接收人确认退款
    apost '/confirm_refund' do
      mids = curr_merchant.descendant_ids << curr_mid
      oa = OperAuth.in(merchant_id: mids).find(@t[:id])
      if curr_uid != oa.recipient_id
        halt_err :user_invalid
      elsif oa.status != -1
        halt_err :already_check
      else
        oa.update(status: 0)
        if oa.pay_order.sync_req
          # 需要使用同步的方式
          opts = oa.pay_order.refund(refund_order: oa.refund_order)
          halt_ok 'success', opts
        else
          oa.pay_order.refund(refund_order: oa.refund_order).notify(self)
        end
      end
    end

    # 授权接收人拒绝退款
    post '/refuse_refund' do
      mids = curr_merchant.descendant_ids << curr_mid
      oa = OperAuth.in(merchant_id: mids).find(@t[:id])
      if curr_uid != oa.recipient_id
        halt_err :user_invalid
      elsif oa.status != -1
        halt_err :already_check
      else
        oa.update(status: 1)
        halt_ok
      end
    end

  end
end
