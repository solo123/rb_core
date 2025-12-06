#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
#
module Ns
  class Url_Cms_BankCards < AppBase
    before do
      login_required!
    end
    
    # 创建
    post '/?' do
      m = poc_merchant
      privs_required! m, 'BankCard/c'
      zt_sign_two = @t.delete(:zt_sign_two)
      d = m.bank_cards.create! @t
      ZtSignUtils.zt_sign_two(m, d) if zt_sign_two && m.dig(:zt_info, :zt_sign_one) # 未达到要求的直接忽略
      halt_ok data: d
    end

    # 中投绑卡
    put '/:id/zt_sign_two' do |id|
      bc = BankCard.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(bc.merchant_id)
      m = bc.merchant
      halt_err :sign_one_incomplete unless m.dig(:zt_info, :zt_sign_one) # 未达到要求的报错

      halt_ok ZtSignUtils.zt_sign_two(m, bc)
    end

    # 中投多级代付绑卡
    post '/ztfzdf_bind' do
      bcs = []
      pm = Merchant.find(@t[:merchant_id]).platform_merchant
      @t[:bank_card_ids].each do |id|
        bc = BankCard.where(merchant_id: @t[:merchant_id]).find(id)
        halt_err :already_ztfzdf_bind if BankCard.where(:merchant_id.in => pm.descendant_ids, account_num: bc[:account_num], ztfzdf_bind: true).exists?
        bcs << bc.slice(:_id, :account_num, :owner_name, :zt_bank_code, :account_type, :idcard_num)
      end
      zb = ZtfzdfBind.create!(merchant_id: @t[:merchant_id], bank_cards: bcs, weburl: @t[:weburl], notify_url: @t[:notify_url])
      halt_ok data: ZtSignUtils.ztfzdf_bind(zb)
    end
    
    # 删除
    delete '/:id' do |id|
      bc = BankCard.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(bc.merchant_id)
      privs_required! bc[:merchant_id], 'BankCard/d'
      bc.destroy
      halt_ok
    end
    
    # 修改
    put '/:id' do |id|
      bc = BankCard.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(bc.merchant_id)
      privs_required! bc[:merchant_id], 'BankCard/u'
      bc.update! @t
      halt_ok
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      bc = BankCard.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(bc.merchant_id)
      privs_required! bc[:merchant_id], 'BankCard/u'
      s.true? ? bc.enable : bc.disable
      halt_ok
    end
    
    # 查询
    get '/:id' do |id|
      bc = BankCard.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(bc.merchant_id)
      privs_required! bc[:merchant_id], 'BankCard/r'
      halt_ok data: bc
    end
    
    # 查询某商户下的所有的银行卡信息
    get '/?' do
      m = poc_merchant
      privs_required! m, 'BankCard/r'
      halt_ok data: m.bank_cards.desc(:priority)
    end

    post '/search' do
      pooul_user_only!
      data = page_by_skip(BankCard.where(@t || {}).desc(:_id))
      mids = data.pluck(:merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        d.merge(merchant_short_name: names[d.merchant_id]['short_name'])
      }
      halt_ok data: data
    end

    # 修改
    put '/:id/default_card' do |id|
      bc = BankCard.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(bc.merchant_id)
      privs_required! bc[:merchant_id], 'BankCard/u'
      
      bc.set priority: Time.current
      halt_ok
    end

    # 导入模板
    post '/import_template' do
      halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant.pooul_merchant?
      pm = curr_merchant.platform_merchant? ? curr_merchant : Merchant.find(params[:platform_merchant_id])
      it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
      headers = ['商户编号','类型：个人/企业','银行名称','银行卡号','银行卡绑定手机','持卡人姓名','持卡人身份证号','设置为分销易默认转账账号：是/否']
      headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it && it[:merchant_alias_name].present?
      csv_fn = "export_csvs/import_bank_cards_tpl_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "导入模板") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          sheet.add_row headers, style: title
        end
        p.serialize(fn_d)
      end
      dt = DownloadToken.create! file_name: csv_fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 批量导入
    post '/import' do
      halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant.pooul_merchant?
      pm = curr_merchant.platform_merchant? ? curr_merchant : Merchant.find(params[:platform_merchant_id])

      err, res = Import.check_bank_card_xlsx(@t[:csv_file][:tempfile], pm.descendant_ids)
      if err.empty?
        import = Import.create!({ subject: 'bank_card', merchant_id: pm.id, total: res.length })
        res.each_with_index do |r, i|
          ts = Time.current.to_i + ((i / 40) * 60) # 一分钟塞40条进去
          import.bank_card_imports << Job::BankCardImport.make_job(row_index: (i + 1), row: r, created_at: ts, updated_at: ts)
        end
        halt_ok
      else
        halt_err msg: err
      end
    end
  
  end
end
