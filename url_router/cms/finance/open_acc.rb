require 'open-uri'

module Ns
  class Url_Cms_Finance_OpenAcc < AppBase

    before do
      login_required!
      # 这里的接口都是给入驻商户用的
      halt_err :not_tenant unless curr_merchant&.tenant_merchant?
      # 开好户了，就不用到这里来了
      halt_err :state_error if [0, 6].include? curr_merchant.direct_before.try(:state)
    end

    # 提交所选择的基金
    post '/fund_lab_pick' do
      # find一次，如果find出错了，说明fund_lab_id不存在
      FundLab.find(@t[:fund_lab_id])
      data = @t.slice(:fund_lab_id, :crs_person_state, :is_agree_protocol, :terminal_type).merge({ state: 1 })
      if curr_merchant.direct_before
        curr_merchant.direct_before.update(data)
      else
        curr_merchant.create_direct_before(data)
      end
      halt_ok
    end

    # 借记卡信息查询
    post '/card_bin_qry' do
      bank_card = BankCard.find(@t[:bank_card_id])
      doc = {
        TAcNo: bank_card.account_num,
        TerminalType: curr_merchant.direct_before[:terminal_type]
      }
      resp = RybUtils.card_bin_qry(curr_merchant, doc)
      bank_card.update(card_bin_qry_resp: resp.under_keys)
      if resp[:code] == 'DS00000'
        curr_merchant.direct_before.update(bank_card_id: @t[:bank_card_id], state: 2)
        halt_ok data: resp.slice(:IsSupportOpenAccount, :NeedUploadFlag, :BankInnerFlag).under_keys
      else
        halt_err msg: resp[:message]
      end
    end

    # 银行卡照片上传
    post '/card_img_upload' do
      bank_card = BankCard.find(curr_merchant.direct_before[:bank_card_id])
      doc = {
        TAcNo: bank_card.account_num,
        CardImgData: Base64.encode64(open(@t[:img_url]){ |io| io.read }).gsub("\n", '')
      }
      resp = RybUtils.card_img_upload(curr_merchant, doc)
      bank_card.update(card_img_upload_resp: resp.under_keys)
      if resp[:code] == 'DS00000'
        curr_merchant.direct_before.update(state: 3)
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 身份证照片上传
    post '/id_photo_upload' do
      doc = {
        a_side: Base64.encode64(open(@t[:a_side]){ |io| io.read }).gsub("\n", ''),
        b_side: Base64.encode64(open(@t[:b_side]){ |io| io.read }).gsub("\n", ''),
      }
      resp = RybUtils.id_photo_upload(curr_merchant, doc)
      curr_merchant.direct_before.update(id_photo_upload_resp: resp.under_keys)
      if resp[:code] == 'DS00000'
        curr_merchant.direct_before.update(state: 4)
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 预风评提交
    post '/que_commit' do
      resp = RybUtils.risk_commit(curr_merchant, @t[:risk_result])
      curr_merchant.direct_before.update(risk_commit_resp: resp.under_keys)
      if resp[:code] == 'DS00000'
        curr_merchant.direct_before.update(perinfo_que_result: @t[:perinfo_result])
        curr_merchant.direct_before.update(state: 5)
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 开户
    post '/account_open' do
      # 开户的时候要事先生成开户流水号并保存下来
      channel_jnl_no = '621692' + Time.now.strftime('%Y%m%d') + Time.now.to_datetime.strftime('%H%M%S%L') + platform_merchant.cmbc_direct[:merchantNo].to_s + '0000'
      curr_merchant.direct_before.update(channel_jnl_no: channel_jnl_no)
      resp = RybUtils.account_open(curr_merchant, @t.slice(:pwd_result, :pwd_result_confirm, :rand_jnl_no, :random), channel_jnl_no).under_keys([])
      curr_merchant.create_direct_info(resp.merge(fund_lab_id: curr_merchant.direct_before[:fund_lab_id]))
      if resp[:code] == 'DS00000' && resp[:e_ac_no_status] == '00' # 00-开户成功
        curr_merchant.direct_before.update(state: 0)
        halt_ok data: { state: 0 }
      elsif resp[:code] == 'DS00000' && resp[:e_ac_no_status] == '02' # 02-开户正在处理中
        curr_merchant.direct_before.update(state: 6)
        halt_ok data: { state: 6 }, msg: '开户正在处理中'
      else
        halt_err msg: resp[:message]
      end
    end

  end
end
