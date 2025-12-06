#frozen_string_literal: true

module Ns
  class Url_Cms_TradeOrders < AppBase
    before do
      login_required!

      if params[:merchant_id] && (!curr_merchant.pooul_merchant? || params[:merchant_id] != curr_mid)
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

      # if curr_merchant.platform_merchant?
      #   @allow_prefix = 'platform_'
      #   @deny_prefix  = 'tenant_'
      # else
      #   @allow_prefix = 'tenant_'
      #   @deny_prefix  = 'platform_'
      # end
    end

    post '/search' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      if curr_merchant.pooul_merchant? && params[:merchant_id] == curr_mid
        qdoc = (@t || {}).merge created_at: params_time_range
      else
        qdoc = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      end
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info

      halt_ok data: page_by_created_at(qable).map{ |o| o.as_json.merge({ pay_order_id: o[:pay_order_id] }.compact_blank) }
    end

    # 今日交易汇总，限制了时间为今日
    post '/today_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      dt = Date.current.all_day
      if curr_merchant.pooul_merchant? && params[:merchant_id] == curr_mid
        qdoc = (@t || {}).merge created_at: dt
      else
        qdoc = (@t || {}).merge :level_code.in => @lcs, created_at: dt
      end
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info

      data = {
        total_income: 0,
        income_count: 0,
        total_expend: 0,
        expend_count: 0,
      }

      qable.each do |to|
        if to._type['Income']
          data[:total_income] += to.total_fee
          data[:income_count] += 1
        else
          data[:total_expend] += to.total_fee
          data[:expend_count] += 1
        end
      end

      halt_ok data: data
    end

    # 查询对应的交易额汇总
    post '/summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      if curr_merchant.pooul_merchant? && params[:merchant_id] == curr_mid
        qdoc = (@t || {}).merge created_at: params_time_range
      else
        qdoc = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      end
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info

      data = {
        total_income: 0,
        total_expend: 0,
      }

      page_by_created_at(qable).each do |to|
        if to._type['Income']
          data[:total_income] += to.total_fee
        else
          data[:total_expend] += to.total_fee
        end
      end

      halt_ok data: data
    end

    post '/search_for_zcy' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      _types = @t.delete(:_types) if @t && @t[:_types]
      if curr_merchant.pooul_merchant? && params[:merchant_id] == curr_mid
        qdoc = (@t || {}).merge created_at: params_time_range
      else
        qdoc = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      end
      qable = TradeOrder.includes(:merchant).where(qdoc)
      qable = qable.in(_type: _types) if _types

      # halt_ok data: page_by_created_at(qable).map { |o| o.as_json.merge(owner_name: o.merchant.dig(:owner, :name)) }

      halt_ok data: page_by_created_at(qable).map { |o|
        d = o.merge(owner_name: o.merchant.dig(:owner, :name))
        biz = (o.try(:pay_type).present? ? PayOrder.find(o.biz_id) : CmbcFund.find(o.biz_id)) rescue nil
        if biz&.credit_order_id.present?
          co = biz.credit_order
          d.merge!(start_at: co.try(:start_at), expire_at: co.try(:expire_at))
        end
        d
      }
    end

    # post '/search_for_mby' do
    #   privs_required! params[:merchant_id], 'Bill/r'

    #   _types = @t.delete(:_types) if @t && @t[:_types]
    #   qdoc  = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
    #   qable = TradeOrder.where(qdoc)
    #   qable = qable.in(_type: _types) if _types

    #   halt_ok data: page_by_created_at(qable).map { |o|
    #     o.as_json.merge(
    #       settle_status: PayOrder.where(_id: o.biz_id).first.try(:settle_status),
    #       plastic_order: PlasticOrder.where(pay_order_id: o.biz_id).first
    #     )
    #   }
    # end

    # 首页今日分时间段汇总
    post '/home_day_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'

      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete(:user_info) if @t && @t[:user_info]
      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      if curr_merchant.pooul_merchant? && params[:merchant_id] == curr_mid
        qdoc = (@t || {}).merge created_at: params_time_range
      else
        qdoc = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      end
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info

      d = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      s = Hash.new { |h, k| h[k] = Hash.new(0) }

      qable.each do |to|
        if to._type['Income']
          d[to.created_at.strftime('%F')][to.created_at.strftime('%H')][:total_fee] += to.total_fee
          d[to.created_at.strftime('%F')][to.created_at.strftime('%H')][:total_trade_fee] += to[:trade_fee].to_i
          d[to.created_at.strftime('%F')][to.created_at.strftime('%H')][:order_count] += 1
          s[to.created_at.strftime('%F')][:total_fee] += to.total_fee
          s[to.created_at.strftime('%F')][:total_trade_fee] += to[:trade_fee].to_i
          s[to.created_at.strftime('%F')][:order_count] += 1
        else
          d[to.created_at.strftime('%F')][to.created_at.strftime('%H')][:total_refund_fee] += to.total_fee
          d[to.created_at.strftime('%F')][to.created_at.strftime('%H')][:total_trade_fee] -= to[:trade_fee].to_i
          d[to.created_at.strftime('%F')][to.created_at.strftime('%H')][:order_count] += 1
          s[to.created_at.strftime('%F')][:total_refund_fee] += to.total_fee
          s[to.created_at.strftime('%F')][:total_trade_fee] -= to[:trade_fee].to_i
          s[to.created_at.strftime('%F')][:order_count] += 1
        end
      end

      m = poc_merchant
      desc_count = m.descendants.where(_type: 'Ns::TenantMerchant').can_use.count

      halt_ok data: { line_data: d, summary: s, desc_count: desc_count }
    end

    EXPORT_TRADE_ORDER_CSV = {
      created_at:                    '创建时间',
      updated_at:                    '更新时间',
      merchant_id:                   '商户编号',
      partner_mch_id:                '自定义编号',
      business_short_name:           '商户简称',
      corporate_full_name:           '商户全称',
      platform_merchant_id:          '平台商户编号',
      platform_partner_mch_id:       '平台自定义编号',
      platform_business_short_name:  '平台商户简称',
      platform_corporate_full_name:  '平台商户全称',
      parent_merchant_id:            '父级商户编号',
      parent_partner_mch_id:         '父级自定义编号',
      parent_business_short_name:    '父级商户简称',
      parent_corporate_full_name:    '父级商户全称',
      _type:                         '类型',
      pay_type:                      '支付类型',
      channel_type:                  '支付渠道',
      pay_order_id:                  '平台支付单号',
      biz_id:                        '平台业务单号',
      mch_biz_id:                    '商户业务单号',
      out_biz_id:                    '渠道业务单号',
      total_fee:                     '总金额',
      settle_rate:                   '手续费率',
      trade_fee:                     '手续费金额',
      settle_fee:                    '应结算金额',
      refund_fee:                    '退款金额',
      op_user_id:                    '操作员编号',
      trade_status:                  '状态',
      user_info:                     '交易对手',
      remarks:                       '备注',
    }
    EXPORT_ROYALTY_PARAMS = {
      trans_in: '分账商户号',
      m_name: '分账商户简称',
      royalty_fee: '分账金额',
      is_originator: '是否主发起方',
      is_trade_fee: '是否手续费承担方',
    }
    EXCEL_COLS = ['A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z',
                  'AA','AB','AC','AD','AE','AF','AG','AH','AI','AJ','AK','AL','AM','AN','AO','AP','AQ','AR','AS','AT','AU','AV','AW','AX','AY','AZ',
                  'BA','BB','BC','BD','BE','BF','BG','BH','BI','BJ','BK','BL','BM','BN','BO','BP','BQ','BR','BS','BT','BU','BV','BW','BX','BY','BZ',
                 ]
    post '/export_order' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      privs_required! params[:merchant_id], 'Bill/r'
      m = Merchant.find(params[:merchant_id])

      _types = @t.delete(:_types) if @t && @t[:_types]
      user_info = @t.delete[:user_info] if @t && @t[:user_info]
      # qdoc  = (@t || {}).merge :merchant_id.in => @mids, created_at: params_time_range
      if curr_merchant.pooul_merchant? && params[:merchant_id] == curr_mid
        qdoc = (@t || {}).merge created_at: params_time_range
      else
        qdoc = (@t || {}).merge :level_code.in => @lcs, created_at: params_time_range
      end
      qable = TradeOrder.where(qdoc)
      qable = qable.in(_type: _types) if _types
      qable = qable.where(user_info: /#{ user_info }/) if user_info
      qable = qable.desc(:created_at)

      if qable.count > 10000
        halt_err :count_out_range
      else
        # 20211227 add 增加分账明细
        rp_hs = Hash.new { |h, k| h[k] = [] }
        rps = RoyaltyParam.in(biz_id: qable.pluck(:biz_id))
        m_names = Merchant.in(_id: rps.pluck(:trans_in).uniq).pluck('id', 'business.short_name').to_h
        rps.each { |rp| rp_hs[rp[:biz_id]] << rp }
        fn = "exports/#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "交易明细") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            title_data = EXPORT_TRADE_ORDER_CSV.values
            # 20190619 add 需要导出的自定义字段
            items = Item::TradeOrder.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id), need_export: true).desc(:sort).all
            title_data = title_data + items.map(&:cn_name) if items.count > 0
            # 20200102 add 配置中需要导出的字段
            extends = MerchantConfig.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id)).first.try(:extends).to_a
            title_data = title_data + extends.map{ |e| e[:cn_name] } if extends.count > 0
            # 20200616 add 需要导出的自定义字段
            po_items = Item::PayOrder.where(merchant_id: (m.tenant_merchant? ? m[:platform_merchant_id] : m.id), need_export: true).desc(:sort).all
            title_data = title_data + po_items.map(&:cn_name) if po_items.count > 0
            # 20201019 add 添加导出title前要将商户字眼全部换掉
            if m.platform_merchant? || m.tenant_merchant?
              pm = m.platform_merchant? ? m : m.platform_merchant
              it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
              title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
            end
            title_count = title_data.count
            # 20211227 add 增加分账明细
            if rp_hs.keys.count > 0
              title_data = title_data + EXPORT_ROYALTY_PARAMS.values
            end
            # 添加title
            sheet.add_row title_data, style: title
            # 上面是title部分，下面是数据部分
            styles = []
            types = []
            num_style = workbook.styles.add_style({ format_code: '0.00' })
            EXPORT_TRADE_ORDER_CSV.keys.each do |k|
              styles << (k =~ /_fee$/i ? num_style : nil)
              types << (k =~ /_fee$/i ? :float : :string)
            end
            # 20200927 add 自定义字段会有科学技术法的影响
            (title_count - EXPORT_TRADE_ORDER_CSV.keys.length).times do |i|
              styles << nil
              types << :string
            end
            # 20211227 add 增加分账明细
            if title_data.count > title_count
              EXPORT_ROYALTY_PARAMS.keys.length.times do |i|
                styles << (i == 2 ? num_style : nil)
                types << (i == 2 ? :float : :string)
              end
            end
            idx = 1
            qable.each do |o|
              idx += 1
              d = o.as_json#.platform_tenant_filter(delete_prefix: @deny_prefix, blank_prefix: @allow_prefix)
              data = EXPORT_TRADE_ORDER_CSV.keys.map do |k|
                if k.in?([:created_at, :updated_at])
                  v = d.try('[]', k.to_s).strftime('%F %T')
                else
                  v = _cent_to_yuan(k, d.try('[]', k.to_s))
                  v = TradeOrder::STATUS_DESC[v.to_i] if k == :trade_status
                  v = TradeOrder::TYPES_DESC[v] if k == :_type
                  v = TradeOrder::PAY_TYPE_DESC[v] if k == :pay_type
                  v = TradeOrder::CHANNEL_TYPE_DESC[v] if k == :channel_type
                  v = o.try(:pay_order_id) if k == :pay_order_id
                  v = 0 if o.class == Ns::TradeOrder::Income::CmbcFund && k == :trade_fee
                  v = o.total_fee.to_yuan if o.class == Ns::TradeOrder::Income::CmbcFund && k == :settle_fee
                end
                v
              end
              # 20190619 add 需要导出的自定义字段
              items.map(&:en_name).each { |en_name| data << o.try(en_name.to_sym) } if items.count > 0
              # 20200102 add 配置中需要导出的字段
              extends.map{ |e| e[:en_name] }.each { |en_name| data << o.dig(:extend_data, en_name.to_sym) } if extends.count > 0
              # 20200616 add 需要导出的自定义字段
              po_items.map(&:en_name).each { |en_name| data << o.try(en_name.to_sym) } if po_items.count > 0
              # 20211227 add 增加分账明细
              if title_data.count > title_count && rp_hs[o[:biz_id]].present?
                rp_d = rp_hs[o[:biz_id]][0]
                data = data + [rp_d[:trans_in], m_names[rp_d[:trans_in]]['short_name'], rp_d[:royalty_fee].to_yuan, rp_d[:is_originator].to_s, rp_d[:is_trade_fee].to_s]
              end
              # 添加数据
              sheet.add_row data, types: types, style: styles
              # 20211227 add 增加分账明细
              if title_data.count > title_count && rp_hs[o[:biz_id]].present?
                if rp_hs[o[:biz_id]].length > 1
                  rp_hs[o[:biz_id]].each_with_index do |rp_d, i|
                    next if i == 0
                    idx += 1
                    rp_data = []
                    rp_styles = []
                    rp_types = []
                    title_count.times do |i|
                      rp_data << ''
                      rp_styles << nil
                      rp_types << :string
                    end
                    EXPORT_ROYALTY_PARAMS.keys.length.times do |i2|
                      rp_styles << (i2 == 2 ? num_style : nil)
                      rp_types << (i2 == 2 ? :float : :string)
                    end
                    rp_data = rp_data + [rp_d[:trans_in], m_names[rp_d[:trans_in]]['short_name'], rp_d[:royalty_fee].to_yuan, rp_d[:is_originator].to_s, rp_d[:is_trade_fee].to_s]
                    # 添加分账数据
                    sheet.add_row rp_data, types: rp_types, style: rp_styles
                  end
                end
                # 添加合并的行列
                title_count.times do |i|
                  sheet.merge_cells(EXCEL_COLS[i] + (idx - rp_hs[o[:biz_id]].length + 1).to_s + ':' +  EXCEL_COLS[i] +  idx.to_s)
                end
              end
            end
          end
          p.serialize(fn_d)
        end

        dt = DownloadToken.create! file_name: fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

    #trade_id=***
    get '/trade_detail' do
      #鉴权。
      o = TradeOrder.find(params[:trade_id])
      privs_required! o[:merchant_id], 'Bill/r'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(o[:merchant_id])

      data = {
        trade_order: o.as_json(except: []).merge(unreceived_fee: o.unreceived_fee),
        royalty_params: RoyaltyParam.where(biz_id: o.biz_id),
      }
      halt_ok data: data
    end

    # 自定义备注更新
    put '/items/:trade_id' do |trade_id|
      o = TradeOrder.find(trade_id)
      # halt_err :not_platform if curr_merchant.id != o[:platform_merchant_id]
      # 20200824 add 验证所操作商户是否下级
      check_is_internal(o[:merchant_id])

      fields = Item::TradeOrder.where(merchant_id: o[:platform_merchant_id])
      fields.each do |f|
        if f[:params_control] && @t[f[:en_name].to_sym].present?
          ps = f[:parameters].to_a
          if o[f[:en_name].to_sym].blank?
            halt_err :params_is_control if @t[f[:en_name].to_sym] != ps[0]
          else
            i = ps.index(o[f[:en_name].to_sym])
            if i.present? && ps[i + 1].present?
              halt_err :params_is_control if @t[f[:en_name].to_sym] != ps[i + 1]
            else
              halt_err :params_is_end
            end
          end
        end
      end
      o.update @t.slice(*fields.map{ |f| f[:en_name].to_sym })

      halt_ok
    end

    # 自定义参数更新，弃用
    put '/custom_fields/:trade_id' do |trade_id|
      o = TradeOrder.find(trade_id)
      privs_required! o[:merchant_id], 'Bill/r'
      # 这笔trade_order的平台商户才能改
      halt_err :not_platform if curr_merchant.id != o[:platform_merchant_id]

      o.partial_update custom_fields: @t

      halt_ok
    end

  end
end
