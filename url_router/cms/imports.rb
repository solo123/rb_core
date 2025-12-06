module Ns
  class Url_Cms_Imports < AppBase
    before do
      login_required!
    end

    # 导入记录列表
    get '/list' do
      # 限定平台商户
      m = poc_merchant
      halt_err :not_correct_priv unless m.platform_merchant? || m[:business_type] == true

      list = Import.where({ subject: params[:subject], merchant_id: m.id }.compact_blank)
      halt_ok data: page(list.desc(:id))
    end

    # 查询单条导入记录
    get '/:id' do |id|
      m = poc_merchant
      import = Import.where(_id: id, merchant_id: m.id).first
      if import
        halt_ok data: { import: import, "#{ import.subject }_imports" => import.send("#{ import.subject }_imports") }
      else
        halt_err msg: '记录不存在'
      end
    end

  end
end
