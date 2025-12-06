module Ns
  class Url_Cms_Finance_Public < AppBase

    before do
      login_required!
      # 这里的接口都是给入驻商户用的
      halt_err :not_tenant unless curr_merchant&.tenant_merchant?
    end

    # 获取密码随机数
    get '/generate_rand' do
      resp = RybUtils.generate_rand(curr_merchant)
      if resp[:code] == 'DS00000'
        halt_ok data: resp.under_keys
      else
        halt_err msg: resp[:message]
      end
    end

    # 获取短信验证码
    get '/get_phone_code' do
      doc = {
        EProtocolAcNo: params[:e_protocol_ac_no],
        MobilePhone: params[:mobile_phone],
        TemplateId: params[:template_id]
      }.compact
      resp = RybUtils.get_phone_code(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok data: resp[:MessageTaskId]
      else
        halt_err msg: resp[:message]
      end
    end

    # 获取Token
    get '/token_generate' do
      resp = RybUtils.token_generate(curr_merchant)
      if resp[:code] == 'DS00000'
        halt_ok data: resp[:Token]
      else
        halt_err msg: resp[:message]
      end
    end

    # 查询行列表和省列表
    get '/qry_pathinfo' do
      resp = RybUtils.qry_pathinfo(curr_merchant.platform_merchant)
      if resp[:code] == 'DS00000'
        bank_list = Json(resp[:BankList]).map(&:under_keys)
        province_list = Json(resp[:ProvinceList]).map(&:under_keys)
        halt_ok data: { bank_list: bank_list, province_list: province_list }
      else
        halt_err msg: resp[:message]
      end
    end

    # 根据省编号查询市列表
    get '/qry_citylist' do
      doc = {
        ProvinceCode: params[:province_code]
      }
      resp = RybUtils.qry_citylist(curr_merchant.platform_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok data: Json(resp[:CityList]).map(&:under_keys)
      else
        halt_err msg: resp[:message]
      end
    end

    # 根据市编号和行编号查询分行列表
    get '/qry_deptlist' do
      doc = {
        BankCode: params[:bank_code],
        CityCode: params[:city_code]
      }
      resp = RybUtils.qry_deptlist(curr_merchant.platform_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok data: Json(resp[:DeptList]).map(&:under_keys)
      else
        halt_err msg: resp[:message]
      end
    end

    # 获取基金信息
    get '/fund_labs' do
      halt_ok data: FundLab.desc(:arby_7).all
    end

    # 获取基金详细信息
    get '/fund_labs/:_id' do |_id|
      fund_lab = FundLab.find(_id)
      fund_icms = fund_lab.fund_icms.where(nav_date: { '$gte' => Date.today - 7.days }).desc(:nav_date)
      halt_ok data: { fund_lab: fund_lab, fund_icms: fund_icms.map(&:basic_info) }
    end

    # 获取预风评题目
    get '/risk_ques' do
      halt_ok data: RiskQue.all
    end

    # 获取个人信息补充问题
    get '/perinfo_ques' do
      halt_ok data: PerinfoQue.all
    end

    # 开户结果查询
    post '/open_qry' do
      if curr_merchant.direct_before.try(:state) != 6
        halt_err :state_error
      end
      resp = RybUtils.account_open_qry(curr_merchant).under_keys([:ChannelJnlNo]) # 这里如果查询结果成功，也不去更新之前开户的流水号
      if resp[:code] == 'DS00000' && resp[:query_status] == '00' # 开户成功
        curr_merchant.direct_info.update(resp.merge(fund_lab_id: curr_merchant.direct_before[:fund_lab_id]))
        curr_merchant.direct_before.update(state: 0)
        halt_ok data: { state: 0 }
      elsif resp[:code] == 'DS00000' && resp[:query_status] == '02' # 开户正在处理中
        halt_ok data: { state: 6 }, msg: '开户正在处理中'
      else
        halt_err msg: resp[:open_message]
      end
    end

    # 不确定交易查询
    post '/qry_tran' do
      doc = {
        OriginateChannelSerialNo: @t[:channel_jnl_no]
      }
      fb = FinanceBuy.find_by!(channel_jnl_no: @t[:channel_jnl_no])
      halt_err :not_exist unless fb

      resp = RybUtils.qry_tran(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        if resp[:Status] == '91'
          halt_err msg: '记录不存在'
        else
          dict = { '00' => 2, '99' => 1, '01' => 3 }
          state_h = { state: dict[resp[:Status]] }
          fb.update(state_h)
          halt_ok data: state_h
        end
      else
        halt_err msg: resp[:message]
      end
    end

  end
end
