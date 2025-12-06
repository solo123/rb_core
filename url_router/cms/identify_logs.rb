# frozen_string_literal: true

module Ns
  class Url_Cms_IdentifyLogs < AppBase

    before do
      pooul_user_only!
    end

    # 查询
    post '/search' do
      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]
      real_name = @t.delete(:real_name) if @t && @t[:real_name]
      idcard_num = @t.delete(:idcard_num) if @t && @t[:idcard_num]

      qable = IdentifyLog.where(@t || {})

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at
      qable = qable.where(real_name: /#{ real_name }/) if real_name
      qable = qable.where(idcard_num: /#{ idcard_num }/) if idcard_num

      data = page(qable)
      mids = data.pluck(:platform_merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        d.merge(platform_merchant_short_name: names[d[:platform_merchant_id]]['short_name'])
      }
      halt_ok data: data
    end

    EXPORT_IDENTIFY_LOGS = {
      _type:                        '认证类型',
      merchant_id:                  '入驻商户id',
      business_short_name:          '入驻商户简称',
      platform_merchant_id:         '平台商户id',
      real_name:                    '姓名',
      idcard_num:                   '身份证号码',
      amount:                       '认证打款金额',
      status:                       '认证状态',
      remark:                       '备注',
      created_at:                   '创建时间',
    }

    # 导出
    post '/export' do
      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]
      real_name = @t.delete(:real_name) if @t && @t[:real_name]
      idcard_num = @t.delete(:idcard_num) if @t && @t[:idcard_num]

      qable = IdentifyLog.where(@t || {})

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at
      qable = qable.where(real_name: /#{ real_name }/) if real_name
      qable = qable.where(idcard_num: /#{ idcard_num }/) if idcard_num

      fn = "exports/identify_logs_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "付款人认证记录") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_IDENTIFY_LOGS.values
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_IDENTIFY_LOGS.keys.each do |k|
            styles << (k =~ /amount$/i ? num_style : nil)
            types << (k =~ /amount$/i ? :float : :string)
          end
          qable.each do |d|
            data = EXPORT_IDENTIFY_LOGS.keys.map do |k|
              if k.in?([:created_at, :updated_at])
                v = d.try('[]', k.to_s).strftime('%F %T')
              else
                v = _cent_to_yuan(k, d.try('[]', k.to_s))
                v = (v == 'Ns::IdentifyLog::Wechat' ? '微信' : '支付宝') if k == :_type
                v = v.true? ? '成功' : '失败' if k == :status
                v = v.to_i.to_yuan if k == :amount && v.present?
              end
              v
            end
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
