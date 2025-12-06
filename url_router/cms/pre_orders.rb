#frozen_string_literal: true

module Ns
  class Url_Cms_PreOrders < AppBase

    before do
      login_required!
    end

    # 搜索
    post '/search' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      mids = m.descendant_ids << m.id

      qdoc  = { :merchant_id.in => mids, created_at: params_time_range }.merge(@t || {})
      qable = PreOrder.where(qdoc)

      halt_ok data: page(qable)
    end

    # 详情
    get '/:id/detail' do |id|
      po = PreOrder.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(po[:merchant_id])
      halt_ok data: po
    end

    # 更改状态
    put '/:id/change_status' do |id|
      po = PreOrder.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(po[:merchant_id])
      halt_err :pre_state_err if po.pre_state != 6
      po.update!(pre_state: -1)
      halt_ok
    end

    # 导入模板
    post '/import_template' do
      pm = curr_merchant.platform_merchant? ? curr_merchant : curr_merchant.platform_merchant
      it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
      headers = ['商户编号','自定义订单号','金额','订单备注','订单失效时间']
      headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
      if @t[:xlsx].present?
        csv_fn = "export_csvs/import_pre_orders_tpl_#{ nonce_str }.xlsx"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        Axlsx::Package.new do |p|
          workbook = p.workbook
          workbook.add_worksheet(:name => "导入模板") do |sheet|
            title = workbook.styles.add_style({ b: true, sz: 12 })
            sheet.add_row headers, style: title
          end
          p.serialize(fn_d)
        end
      else
        csv_fn = "export_csvs/import_pre_orders_tpl_#{ nonce_str }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        CSV.create_with_bom(fn_d) { |csv| csv << headers }
      end
      dt = DownloadToken.create! file_name: csv_fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 导入，xlsx
    post '/import_with_xlsx' do
      errs = []
      idx = 0
      datas = []
      workbook = Roo::Spreadsheet.open(@t[:csv_file][:tempfile].path)
      worksheets = workbook.sheets
      worksheets.each do |worksheet|
        workbook.sheet(worksheet).each do |r|
          row = r.map { |cell| cell.to_s }
          if row.length != 5
            errs = ["导入格式不对，请按照模板填写"]
            break
          end
          if idx > 200
            errs = ["导入数据太大，不能超过200条"]
            break
          end
          if idx != 0
            m = curr_merchant.descendants.where(id: row[0]).first
            if m.blank?
              errs << "第#{ idx }行商户号无匹配"
              idx += 1
              next
            end

            if errs.empty?
              data = {
                merchant_id: m.id,
                mch_pre_id: (row[1].present? ? row[1] : nonce_str),
                total_fee: row[2].to_cent,
                body: row[3],
                time_expire: (row[4].present? ? row[4] : 24.hours.from_now),
              }
              datas << data
            end
          end
          idx += 1
        end
      end

      if errs.empty?
        datas.each { |d| PreOrder.create!(d) }
        halt_ok
      else
        halt_err(msg: errs)
      end
    end

    # 导入
    post '/import' do
      errs = []
      idx = 0
      datas = []
      CSV.foreach(@t[:csv_file][:tempfile], encoding: "GBK:UTF-8") do |row|
        if idx == 0
          idx += 1
          next
        end
        m = curr_merchant.descendants.find(row[0].sub('`', ''))
        if m.blank?
          errs << "第#{ idx }行商户号无匹配"
          idx += 1
          next
        end
        data = {
          merchant_id: m.id,
          mch_pre_id: (row[1].to_s.sub('`', '').present? ? row[1].to_s.sub('`', '') : nonce_str),
          total_fee: row[2].sub('`', '').to_cent,
          body: row[3].sub('`', ''),
          time_expire: (row[4].to_s.sub('`', '').present? ? row[4].to_s.sub('`', '') : 24.hours.from_now),
        }
        datas << data
        idx += 1
        if idx > 200
          errs << '不能超过200行数据'
          break
        end
      end

      if errs.empty?
        datas.each { |d| PreOrder.create!(d) }
        halt_ok
      else
        halt_err(msg: errs)
      end
    end

  end
end
