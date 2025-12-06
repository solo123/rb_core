# frozen_string_literal: true

module Ns
  class Url_Cms_RefundOrders < AppBase

    before do
      login_required!
    end

    # 搜索
    post '/search' do
      pooul_user_only!
      qdoc = {
        merchant_id: params[:merchant_id],
        created_at: params_time_range,
        status: @t[:status],
        _id: @t[:_id],
        mch_refund_id: @t[:mch_refund_id],
      }.compact_blank

      data = RefundOrder.includes(:merchant).where(qdoc)

      if @t[:ids].present?
        data = data.in(_id: @t[:ids])
      end

      halt_ok data: page(data).map{ |d|
        d.as_json + {
          pay_order_id: d.pay_order_id,
          merchant_info: d.merchant.try(:basic_info),
          platform_merchant_info: d.merchant.try(:platform_merchant).try(:basic_info),
        }
      }
    end

  end
end
