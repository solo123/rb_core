# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_InternalTransfers < AppBase

    before do
      login_required!
    end

    post '/search' do
      # ta = params[:time_start] && Time.at(params[:time_start].to_i) || Date.current.to_time
      # tb = params[:time_end] && Time.at(params[:time_end].to_i) || Time.current
      # t_rng = ta..tb
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find params[:merchant_id]
      privs_required! m, 'Bill/r'

      qdoc = (@t || {}) + {created_at: params_time_range}
      qable = InternalTransfer.where(qdoc)
      qable = m.tenant_merchant? ? qable.or({payee_merchant_id: m.id}, {payer_merchant_id: m.id}) : qable.where(platform_merchant_id: m.id)
      halt_ok data: page(qable.desc(:id))#, d: qdoc, c: InternalTransfer.where(qdoc).count
    end

    EXPORT_INTERNAL_TRANSFERS_CSV = {
      created_at:               '转账时间',
      _id:                      '流水号',
      amount:                   '金额',
      payer_merchant_name:      '付款方',
      payee_merchant_name:      '收款方',
      remarks:                  '备注',
      status:                   '状态',
    }
    post '/export' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find params[:merchant_id]
      privs_required! m, 'Bill/r'

      qdoc = (@t || {}) + {created_at: params_time_range}
      qable = InternalTransfer.includes(:payer_merchant, :payee_merchant).where(qdoc)
      qable = m.tenant_merchant? ? qable.or({payee_merchant_id: m.id}, {payer_merchant_id: m.id}) : qable.where(platform_merchant_id: m.id)

      if qable.count > 10000
        halt_err :count_out_range
      else
        fn = "exports/#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "调账明细") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            title_data = EXPORT_INTERNAL_TRANSFERS_CSV.values
            # 添加title
            sheet.add_row title_data, style: title
            # 上面是title部分，下面是数据部分
            styles = []
            types = []
            num_style = workbook.styles.add_style({ format_code: '0.00' })
            EXPORT_INTERNAL_TRANSFERS_CSV.keys.each do |k|
              styles << (k == 'amount' ? num_style : nil)
              types << (k == 'amount' ? :float : :string)
            end
            qable.each do |o|
              data = [
                o.created_at.strftime('%F %T'),
                o.id,
                o.amount.to_yuan,
                o.payer_merchant&.business.try('[]', :short_name),
                o.payee_merchant&.business.try('[]', :short_name),
                o.remarks,
                o.status ? '成功' : '失败',
              ]
              # 添加数据
              sheet.add_row data, types: types, style: styles
            end
          end
          p.serialize(fn_d)
        end

        dt = DownloadToken.create! file_name: fn
        halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
      end
    end

    # 获取转账的回执单
    get '/trans_receipt' do
      tr = InternalTransfer.find(params[:_id])
      receipts = TransReceipt.where(internal_transfer_id: tr.id).all
      if receipts.count > 0
        data = receipts.map do |r|
          if r.file_name.present? && File.exists?(PooulDailyBillSummary::ZIP_DIR + r.file_name)
            dt = DownloadToken.create! file_name: r.file_name
            MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
          else
            fn = "exports/#{ nonce_str }.pdf"
            fn_d = PooulDailyBillSummary::ZIP_DIR + fn
            pm = PlatformMerchant.find(tr[:platform_merchant_id])
            File.write(fn_d, Base64.strict_decode64(DdsytUtils.trans_receipt(pm, r)))
            dt = DownloadToken.create! file_name: fn
            r.update!(file_name: fn)
            MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
          end
        end
        halt_ok data: data
      else
        halt_err :no_receipts
      end
    end

    get '/:internal_transfer_id' do |tr_id|
      halt_ok data: InternalTransfer.find(tr_id)
    end

    put '/hide/:internal_transfer_id' do |tr_id|
      d = InternalTransfer.find(tr_id)
      pm = PlatformMerchant.find(d[:platform_merchant_id])
      mc = pm.merchant_config
      halt_err :cannot_hide_transfer unless mc[:hide_transfer]
      d.update!(hide: true)
      # 更新trade_order
      expend = TradeOrder::Expend::InternalTransfer.where(biz_id: d.id).first
      expend.update!(hide: true) if expend.present?
      income = TradeOrder::Income::InternalTransfer.where(biz_id: d.id).first
      income.update!(hide: true) if income.present?
      halt_ok
    end

  end
end
