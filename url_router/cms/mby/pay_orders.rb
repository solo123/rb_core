#frozen_string_literal: true

module Ns
  class Url_Cms_Mby_PayOrders < AppBase
    before do
      login_required!

      if params[:merchant_id]
        if params[:desc] == '2'
          if curr_merchant.tenant_merchant? && !curr_merchant.platform_merchant.merchant_config.try(:history_data)
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids, end_at: nil).pluck(:level_code)
          else
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids).pluck(:level_code)
          end
          @lcs = @lcs + LevelCodeHistory.where(merchant_id: params[:merchant_id]).pluck(:level_code)
        elsif params[:desc] == '1'
          if curr_merchant.tenant_merchant? && !curr_merchant.platform_merchant.merchant_config.try(:history_data)
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids, end_at: nil).pluck(:level_code)
          else
            mids = Merchant.find(params[:merchant_id]).descendant_ids
            @lcs = LevelCodeHistory.where(:merchant_id.in => mids).pluck(:level_code)
          end
        else
          @lcs = LevelCodeHistory.where(merchant_id: params[:merchant_id]).pluck(:level_code)
        end
      end
    end

    # 与订单有关的汇总
    get '/order_summary' do
      # privs_required! params[:merchant_id], 'Bill/r'
      pm = Merchant.find(params[:merchant_id])
      main_m = pm.next_level.first

      qdoc  = { :level_code.in => LevelCodeHistory.where(merchant_id: main_m.id).pluck(:level_code), trade_state: 0 }
      params[:time_start] = Date.today.at_beginning_of_month.beginning_of_day
      params[:time_end] = Date.today.at_end_of_month.end_of_day
      t_rng = { created_at: params_time_range }
      data = {
        not_settle_count: PayOrder.where(qdoc).where(settle_status: nil).count,
        not_settle_total_fee: PayOrder.where(qdoc).where(settle_status: nil).sum(:settle_fee),
        platform_no_settle_total_fee: PayOrder.where(qdoc).where(t_rng).where(settle_status: 2).sum(:settle_fee),
        platform_with_settle_total_fee: RoyaltyParam.where(t_rng).where(source:3, status: 2, trans_in: main_m.id).sum(:royalty_fee),
        tenant_with_settle_total_fee: RoyaltyParam.where(t_rng).where(source:3, status: 2).ne(trans_in: main_m.id).sum(:royalty_fee),
      }

      halt_ok data: data
    end

    # 入驻订单汇总
    get '/tenant_order_summary' do
      tm = Merchant.find(params[:merchant_id])

      params[:time_start] = Date.today.beginning_of_day
      params[:time_end] = Date.today.end_of_day
      today_rng = { created_at: params_time_range }

      data = {
        today_count: PlasticOrder.where(middle_merchant_id: tm.id).where(today_rng).count,
        today_total_fee: RoyaltyParam.where(trans_in: tm.id).where(today_rng).sum(&:royalty_fee),
        balance: tm.balance,
        not_settle_total_fee: RoyaltyParam.where(trans_in: tm.id, status: 1).sum(&:royalty_fee),
      }

      halt_ok data: data
    end

    # pay_order搜索
    post '/search' do
      privs_required! params[:merchant_id], 'Bill/r'

      pay_types = @t.delete(:pay_types) if @t && @t[:pay_types]
      plastic_order_cond = @t.delete(:plastic_order) if @t && @t[:plastic_order]
      qdoc  = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      qable = PayOrder.includes(:plastic_order).where(qdoc)
      qable = qable.in(pay_type: pay_types) if pay_types
      if plastic_order_cond
        po_ids = PlasticOrder.where(plastic_order_cond).pluck(:pay_order_id)
        qable = qable.in(_id: po_ids)
      end

      halt_ok data: page_by_created_at(qable).map { |o|
        o.as_json.merge(
          plastic_order: o.plastic_order
        )
      }
    end

    # plastic_orders搜索
    post '/plastic_orders/search' do
      privs_required! params[:merchant_id], 'Bill/r'

      qable = PlasticOrder.includes(:pay_order).where(created_at: params_time_range, middle_merchant_id: params[:merchant_id])

      halt_ok data: page_by_created_at(qable).map { |o|
        o.as_json.merge(
          pay_order: o.pay_order
        )
      }
    end

    EXPORT_MBY_PAY_ORDER_CSV = {
      created_at:                    '创建时间',
      middle_info_merchant_id:       '渠道编号',
      middle_info_short_name:        '渠道名称',
      middle_owner_mobile:           '渠道电话号码',
      real_name:                     '客户名称',
      mobile:                        '客户手机号码',
      depart_name:                   '科室',
      category_name:                 '项目',
      pay_type:                      '支付类型',
      pay_order_id:                  '平台支付单号',
      total_fee:                     '总金额',
      settle_rate:                   '手续费率',
      trade_fee:                     '手续费',
      settle_fee:                    '应结算金额',
      settle_status:                 '结算状态',
      split_rate:                    '多方结算费率',
      split_fee:                     '多方结算费',
      # 合并单元格内容
      middle_merchant_id:            '分账渠道编号',
      middle_merchant_short_name:    '分账渠道名称',
      royalty_fee:                   '分账金额',
    }
    EXPORT_MBY_PAY_ORDER_COLUMN = [*'A'..'Q']
    post '/export' do
      privs_required! params[:merchant_id], 'Bill/r'
      m = Merchant.find(params[:merchant_id])

      pay_types = @t.delete(:pay_types) if @t && @t[:pay_types]
      plastic_order_cond = @t.delete(:plastic_order) if @t && @t[:plastic_order]
      qdoc  = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      qable = PayOrder.includes(:plastic_order).where(qdoc)
      qable = qable.in(pay_type: pay_types) if pay_types
      if plastic_order_cond
        po_ids = PlasticOrder.where(plastic_order_cond).pluck(:pay_order_id)
        qable = qable.in(_id: po_ids)
      end

      if qable.count > 10000
        halt_err :count_out_range
      else
        fn = "exports/#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "交易明细") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            title_data = EXPORT_MBY_PAY_ORDER_CSV.values
            sheet.add_row title_data, style: title
            # 上面是title部分，下面是数据部分
            styles = []
            types = []
            num_style = workbook.styles.add_style({ format_code: '0.00' })
            EXPORT_MBY_PAY_ORDER_CSV.keys.each do |k|
              styles << (k =~ /_fee$/i ? num_style : nil)
              types << (k =~ /_fee$/i ? :float : :string)
            end
            merge_idx = []
            row_i = 2
            qable.each do |o|
              plastic_order = o.plastic_order
              data = [
                o.created_at.strftime('%F %T'),
                plastic_order ? plastic_order.middle_merchant_info[:merchant_id] : '',
                plastic_order ? plastic_order.middle_merchant_info[:business_short_name] : '',
                plastic_order ? plastic_order.middle_merchant_info[:owner_mobile] : '',
                plastic_order ? plastic_order[:real_name] : '',
                plastic_order ? plastic_order[:mobile] : '',
                plastic_order ? Category.where(_id: plastic_order[:depart_id]).first&.name : '',
                plastic_order ? plastic_order.category_name : '',
                TradeOrder::PAY_TYPE_DESC[o.pay_type],
                o.id,
                o.total_fee.to_yuan,
                o.settle_rate,
                o.trade_fee.to_yuan,
                o.settle_fee.to_yuan,
                PayOrder::SETTLE_STATUS[o[:settle_status]],
              ]
              royalty_params = RoyaltyParam.where(biz_id: o.id).all
              # 如果有分账参数存在，就需要展示分账费相关字段
              if royalty_params.present?
                split_fee = calc_trade_fee(o.total_fee, o.pay_route[:split_rate])
                data = data + [o.pay_route[:split_rate], split_fee.to_yuan]
                # 此时还要将分账信息展示，并且后续要合并单元格
                total_royalty_fee = 0
                royalty_params.each_with_index do |r, i|
                  unless r.is_originator
                    r_data = data + [r.trans_info[:merchant_id], r.trans_info[:business_short_name], r[:royalty_fee].to_yuan]
                    total_royalty_fee += r[:royalty_fee]
                    sheet.add_row r_data, types: types, style: styles
                    merge_idx << [row_i] if i == 0
                    row_i += 1
                  end
                end
                origin_r = royalty_params.select{ |r| r.is_originator == true }.first
                origin_r_fee = o.settle_fee - split_fee - total_royalty_fee
                origin_r_data = data + [origin_r.trans_info[:merchant_id], origin_r.trans_info[:business_short_name], origin_r_fee.to_yuan]
                sheet.add_row origin_r_data, types: types, style: styles
                merge_idx.last << row_i
                row_i += 1
              else
                data = data + ['', '', '', '', '']
                sheet.add_row data, types: types, style: styles
                row_i += 1
              end
            end
            # 合并单元格，从下至上
            merge_idx.reverse.each do |arr|
              EXPORT_MBY_PAY_ORDER_COLUMN.each do |col|
                sheet.merge_cells("#{ col }#{ arr[0] }:#{ col }#{ arr[1] }")
              end
            end
          end
          p.serialize(fn_d)
        end

        dt = DownloadToken.create! file_name: fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

  end
end
