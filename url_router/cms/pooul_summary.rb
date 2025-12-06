# frozen_string_literal: true

module Ns
  class Url_Cms_PooulSummary < AppBase

    before do
      login_required!
    end

    # 下属商户所有交易汇总
    get '/sub_merchants_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      # privs_required! params[:merchant_id], 'Bill/r'
      dt_rng = params[:date_start].to_date..params[:date_end].to_date

      m = Merchant.find(params[:merchant_id])
      mids = m.descendant_ids
      # s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in =>  mids, w_date: dt_rng).desc(:w_date).each do |d|
      # PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          if k == 'total'
            v.each do |k2, v2|
              s[d.merchant_id][k2] += v2
            end
          end
        end
      end
      data = []
      s.each do |mid, summary|
        m = Merchant.find(mid)
        parent = m.parent
        data << {
          merchant_id: m.id,
          merchant_info: {
            merchant_id: m.id,
            merchant_type: m._type,
            partner_mch_id: m[:partner_mch_id],
            business_short_name: m.dig(:business, :short_name),
            owner_name: m.dig(:owner, :name),
          },
          parent_info: {
            merchant_id: parent.id,
            merchant_type: parent._type,
            partner_mch_id: parent[:partner_mch_id],
            business_short_name: parent.dig(:business, :short_name),
            owner_name: m.dig(:owner, :name),
          },
          summary: summary
        }
      end
      halt_ok data: data
    end

    EXPORT_SUB_MERCHANTS_SUMMARY = {
      merchant_id:                  '商户编号',
      partner_mch_id:               '自定义商户编号',
      business_short_name:          '商户简称',
      parent_business_short_name:   '父级商户简称',
      total_fee:                    '交易金额',
      order_count:                  '交易笔数',
      total_trade_fee:              '交易手续费',
      total_settle_fee:             '应结算金额',
      total_refund_fee:             '退款金额',
      amount_settle_fee:            '实际结算金额'
    }
    # 导出下属商户所有交易汇总
    get '/export_sub_merchants_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      dt_rng = params[:date_start].to_date..params[:date_end].to_date

      m = Merchant.find(params[:merchant_id])
      mids = m.descendant_ids
      # s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in =>  mids, w_date: dt_rng).desc(:w_date).each do |d|
      # PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          if k == 'total'
            v.each do |k2, v2|
              s[d.merchant_id][k2] += v2
            end
          end
        end
      end
      fn = "exports/#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "汇总") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_SUB_MERCHANTS_SUMMARY.values
          # 20201019 add 添加导出title前要将商户字眼全部换掉
          if m.platform_merchant? || m.tenant_merchant?
            pm = m.platform_merchant? ? m : m.platform_merchant
            it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
            title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
          end
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_SUB_MERCHANTS_SUMMARY.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          s.each do |mid, summary|
            m = Merchant.find(mid)
            data = [
              mid,
              m[:partner_mch_id],
              m.dig(:business, :short_name),
              m.parent.dig(:business, :short_name),
              _cent_to_yuan('total_fee', summary['total_fee']),
              summary['order_count'],
              _cent_to_yuan('total_trade_fee', summary['total_trade_fee']),
              _cent_to_yuan('total_settle_fee', summary['total_settle_fee']),
              _cent_to_yuan('total_refund_fee', summary['total_refund_fee']),
              _cent_to_yuan('amount_settle_fee', summary['amount_settle_fee']),
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end

      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 下属平台商户交易汇总列表
    get '/platform_merchants_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      dt_rng = params[:date_start].to_date..params[:date_end].to_date

      m = Merchant.find(params[:merchant_id])
      mids = m.descendant_ids
      # s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in =>  mids, w_date: dt_rng).ne(platform_merchant_id: nil).desc(:w_date).each do |d|
      # PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          if k == 'total'
            v.each do |k2, v2|
              s[d.platform_merchant_id][k2] += v2
            end
          end
        end
      end
      data = []
      s.each do |mid, summary|
        m = Merchant.find(mid)
        partner = m.partner_parent
        data << {
          merchant_id: m.id,
          business_short_name: m.dig(:business, :short_name),
          partner_business_short_name: partner.dig(:business, :short_name),
          summary: summary
        }
      end
      halt_ok data: data
    end

    EXPORT_PLATFORM_MERCHANTS_SUMMARY = {
      merchant_id:                  '商户编号',
      business_short_name:          '商户简称',
      partner_business_short_name:  '所属分行',
      total_fee:                    '交易金额',
      order_count:                  '交易笔数',
      total_trade_fee:              '交易手续费',
      total_settle_fee:             '应结算金额',
      total_refund_fee:             '退款金额',
      amount_settle_fee:            '实际结算金额'
    }
    # 导出下属平台商户交易汇总
    get '/export_platform_merchants_summary' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      dt_rng = params[:date_start].to_date..params[:date_end].to_date

      m = Merchant.find(params[:merchant_id])
      mids = m.descendant_ids
      # s = Hash.new { |h, k| h[k] = Hash.new { |h, k| h[k] = Hash.new(0) }}
      s = Hash.new { |h, k| h[k] = Hash.new(0) }
      PooulDailyBillSummary.where(:merchant_id.in =>  mids, w_date: dt_rng).ne(platform_merchant_id: nil).desc(:w_date).each do |d|
      # PooulDailyBillSummary.where(:level_code.in =>  @lcs, w_date: dt_rng).desc(:w_date).each do |d|
        d.summary.each do |k, v|
          if k == 'total'
            v.each do |k2, v2|
              s[d.platform_merchant_id][k2] += v2
            end
          end
        end
      end
      fn = "exports/#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "汇总") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          sheet.add_row EXPORT_PLATFORM_MERCHANTS_SUMMARY.values, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_PLATFORM_MERCHANTS_SUMMARY.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          s.each do |mid, summary|
            m = Merchant.find(mid)
            data = [
              mid,
              m.dig(:business, :short_name),
              m.partner_parent.dig(:business, :short_name),
              _cent_to_yuan('total_fee', summary['total_fee']),
              summary['order_count'],
              _cent_to_yuan('total_trade_fee', summary['total_trade_fee']),
              _cent_to_yuan('total_settle_fee', summary['total_settle_fee']),
              _cent_to_yuan('total_refund_fee', summary['total_refund_fee']),
              _cent_to_yuan('amount_settle_fee', summary['amount_settle_fee']),
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end

      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 获取平台商户旗下入驻数量列表
    get '/tenant_merchants_quantity' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      data = m.descendants.can_use.where(_type: 'Ns::PlatformMerchant').map do |m|
        {
          merchant_id: m.id,
          partner_business_short_name: m.partner_parent.dig(:business, :short_name),
          short_name: m.dig(:business, :short_name),
          full_name: m.dig(:corporate, :full_name),
          created_at: m.created_at,
          tenant_quantity: m.descendants.can_use.count,
        }
      end
      halt_ok data: data
    end

    EXPORT_TENANT_MERCHANTS_QUANTITY = {
      merchant_id:                  '商户编号',
      partner_business_short_name:  '所属分行',
      short_name:                   '商户简称',
      full_name:                    '商户全称',
      created_at:                   '创建时间',
      tenant_quantity:              '入驻数量',
    }
    # 导出平台商户旗下入驻数量列表
    get '/export_tenant_merchants_quantity' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])

      fn = "exports/#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "汇总") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          sheet.add_row EXPORT_TENANT_MERCHANTS_QUANTITY.values, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_TENANT_MERCHANTS_QUANTITY.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          m.descendants.can_use.where(_type: 'Ns::PlatformMerchant').map do |m|
            data = [
              m.id,
              m.partner_parent.dig(:business, :short_name),
              m.dig(:business, :short_name),
              m.dig(:corporate, :full_name),
              m.created_at,
              m.descendants.can_use.count,
            ]
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end

      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

  end
end
