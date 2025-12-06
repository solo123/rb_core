module Ns
  class Url_Cms_Finance_RybProd < AppBase

    before do
      login_required!
      # 这里的接口都是给入驻商户用的
      halt_err :not_tenant unless curr_merchant&.tenant_merchant?
      # 未开好户的状态无法使用这里的接口
      halt_err :state_error if curr_merchant.direct_before.try(:state) != 0
    end

    # 如意宝客户收益明细查询
    post '/his_income_qry' do
      doc = {
        BeginDate: @t[:begin_date],
        EndDate: @t[:end_date],
        BeginNumber: @t[:begin_number],
        QueryNumber: @t[:query_number]
      }
      resp = RybUtils.his_income_qry(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        list = Json(resp[:List]).map { |r| r.under_keys }
        halt_ok data: { total_count: resp[:TotalCount], list: list }
      else
        halt_err msg: resp[:message]
      end
    end

    # 签约、解约
    post '/ryb_open_acc' do
      doc = {
        PwdResult: @t[:pwd_result],
        RandJnlNo: @t[:rand_jnl_no],
        Random: @t[:random]
      }
      if @t[:fund_lab_id]
        doc[:SignType] = '01' # 签约
        doc[:ProdSubId] = FundLab.find(@t[:fund_lab_id]).code
      else
        doc[:SignType] = '02' # 解约
        doc[:ProdSubId] = FundLab.find(curr_merchant.direct_info[:fund_lab_id]).code
      end
      resp = RybUtils.ryb_open_acc(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        curr_merchant.direct_info.update(fund_lab_id: @t[:fund_lab_id].to_i)
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 入金
    post '/buy' do
      doc = {
        Amount: @t[:amount].to_f / 100,
        PwdResult: @t[:pwd_result],
        RandJnlNo: @t[:rand_jnl_no],
        Random: @t[:random],
        Remark: @t[:remark],
        Token: @t[:token]
      }
      resp = RybUtils.buy(curr_merchant, doc)
      fb = FinanceBuy.create!({
        channel_jnl_no: resp[:ChannelJnlNo],
        amount: @t[:amount],
        resp_code: resp[:code],
        message: resp[:message],
        trans_result: resp[:TransResult],
        merchant: curr_merchant
      })
      if resp[:code] == 'DS00000'
        fb.update(state: 2) # 成功
        halt_ok
      elsif resp[:code] == 'DS02059'
        state_h = { state: 1 }
        fb.update(state_h) # 处理中
        halt_ok data: state_h
      else
        fb.update(state: 3) # 失败
        halt_err msg: resp[:message]
      end
    end

    # 快速赎回
    post '/redeem_t0' do
      bc = BankCard.find(curr_merchant.dig(:direct_before, :bank_card_id))
      doc = {
        Amount: @t[:amount].to_f / 100,
        PwdResult: @t[:pwd_result],
        RandJnlNo: @t[:rand_jnl_no],
        Random: @t[:random],
        # 汇款方式：如果是民生，则选择本行，非民生，选择网银互联
        PayPath: bc.dig(:card_bin_qry_resp, :BankInnerFlag) == '0' ? '3' : '0',
        Remark: @t[:remark],
        Token: @t[:token],
        LargeAmountFlag: @t[:large_amount_flag]
      }
      resp = RybUtils.redeem_t0(curr_merchant, doc)
      fr = FinanceRedeem.create!({
        subject: 1,
        channel_jnl_no: resp[:ChannelJnlNo],
        amount: @t[:amount],
        resp_code: resp[:code],
        message: resp[:message],
        merchant: curr_merchant
      })
      if resp[:code] == 'DS00000'
        fr.update(state: 2) # 成功
        halt_ok
      elsif ['DS03H01', 'DS03J01', 'DS02057'].include? resp[:code]
        state_h = { state: 1 }
        fr.update(state_h) # 处理中
        halt_ok data: state_h
      else
        fr.update(state: 3) # 失败
        halt_err msg: resp[:message]
      end
    end

    # 普通赎回
    post '/redeem_t1' do
      doc = {
        Amount: @t[:amount].to_f / 100,
        PwdResult: @t[:pwd_result],
        RandJnlNo: @t[:rand_jnl_no],
        Random: @t[:random],
        ProvinceCode: @t[:province_code],
        CityCode: @t[:city_code],
        BankCode: @t[:bank_code],
        PayeeClearBankId: @t[:payee_clear_bank_id],
        PayeeClearBankName: @t[:payee_clear_bank_name],
        Remark: @t[:remark],
        Token: @t[:token],
        LargeAmountFlag: @t[:large_amount_flag]
      }.compact
      resp = RybUtils.redeem_t1(curr_merchant, doc)
      fr = FinanceRedeem.create!({
        subject: 2,
        channel_jnl_no: resp[:ChannelJnlNo],
        amount: @t[:amount],
        resp_code: resp[:code],
        message: resp[:message],
        merchant: curr_merchant
      })
      if resp[:code] == 'DS00000'
        fr.update(state: 2) # 成功
        halt_ok
      else
        fr.update(state: 3) # 失败
        halt_err msg: resp[:message]
      end
    end

  end
end
