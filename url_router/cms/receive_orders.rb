# frozen_string_literal: true

module Ns
  class Url_Cms_ReceiveOrders < AppBase

    before do
      login_required!
    end

    # 创建认款记录(交易后认款，用于单笔交易，可认款给多个)
    post '/single' do
      all_receive_mids = @t[:receives].map{ |r| r[:merchant_id] }.uniq.compact_blank
      if @t[:biz_type] == 'trade_order'
        biz = TradeOrder.find(@t[:biz_id])
        # trade_order验证传进来的关联方是否都已经关联
        mr_mids = MerchantRelation.where(sub_merchant_id: biz[:merchant_id]).pluck(:up_merchant_id)
        halt_err :receive_merchant_err if (all_receive_mids - mr_mids).length > 0
      else
        biz = EcpRedund.find_by(transSeqNo: @t[:biz_id])
        # ecp_redund验证关联方是否都为该平台下业务员
        pm = PlatformMerchant.find(biz[:platform_merchant_id])
        business_mids = pm.descendants.where(business_type: true).pluck(:id)
        halt_err :receive_merchant_err if (all_receive_mids - business_mids).length > 0
        # 如果是主账簿流水，业务员只能认领给自己，而平台操作则可以认领给所有业务员
        halt_err :receive_merchant_err if curr_merchant.tenant_merchant? && !(all_receive_mids.length == 1 && all_receive_mids[0] == curr_mid)
      end
      # 认款金额不得大于当前未认领金额
      all_receive_fee = @t[:receives].inject(0){ |sum, r| sum + r[:receive_fee].to_i }
      halt_err :receive_fee_err if all_receive_fee > biz.unreceived_fee
      # 获取认款类型
      if @t[:receive_type_id].present?
        type = DataType::Receive.find(@t[:receive_type_id])
        @t[:receive_type_name] = type.name
      end
      @t[:receives].each do |r|
        doc = @t.slice(:biz_id, :receive_type_id, :receive_type_name, :note) + {
          platform_merchant_id: biz[:platform_merchant_id],
          up_merchant_id: r[:merchant_id],
          sub_merchant_id: biz[:merchant_id],
          receive_fee: r[:receive_fee],
          op_user_id: curr_uid,
        }
        ReceiveOrder.Constget(@t[:biz_type]).create!(doc)
      end
      halt_ok
    end

    # 多条交易批量认款给某个
    post '/batch' do
      if @t[:trade_ids].present?
        bizs = TradeOrder.in(_id: @t[:trade_ids])
        @t[:biz_type] = 'trade_order'
      elsif @t[:transSeqNos].present?
        bizs = EcpRedund.in(transSeqNo: @t[:transSeqNos])
        @t[:biz_type] = 'ecp_redund'
      else
        halt_err :biz_params_err
      end
      # 业务员只能批量认领给自己
      halt_err :receive_merchant_err if curr_merchant[:business_type] == true && @t[:up_merchant_id] != curr_mid
      # 获取认款类型
      if @t[:receive_type_id].present?
        type = DataType::Receive.find(@t[:receive_type_id])
        @t[:receive_type_name] = type.name
      end
      bizs.each do |biz|
        doc = @t.slice(:up_merchant_id, :receive_type_id, :receive_type_name, :note) + {
          biz_id: biz[:transSeqNo] || biz.id, # 先取ecp_redund，再取trade_order
          platform_merchant_id: biz[:platform_merchant_id],
          sub_merchant_id: biz[:merchant_id],
          receive_fee: biz.unreceived_fee,
          op_user_id: curr_uid,
        }
        ReceiveOrder.Constget(@t[:biz_type]).create!(doc)
      end
      halt_ok
    end

    # 查询认款明细
    post '/search' do
      if curr_merchant.platform_merchant?
        ros = ReceiveOrder.where(platform_merchant_id: curr_mid)
        mid = @t.delete(:merchant_id) if @t && @t[:merchant_id].present?
        ros = ros.or({ up_merchant_id: mid }, { sub_merchant_id: mid }) if mid
      else
        mids = curr_merchant.descendant_ids << curr_mid
        if @t.delete(:type) == 'up'
          ros = ReceiveOrder.in(up_merchant_id: mids)
        else
          ros = ReceiveOrder.in(sub_merchant_id: mids)
        end
      end
      halt_ok data: page(ros.where(@t || {}))
    end

    # 查询某一biz单的认款明细
    get '/search_for_biz' do
      # 如果当前商户没认领，或者不是biz单的上级，也可以查看到
      # ? 是否要补充校验规则，比如校验到该业务单所属平台商户旗下的商户，才可以看
      halt_ok data: ReceiveOrder.where(biz_id: params[:biz_id])
    end

  end
end
