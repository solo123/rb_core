module Ns
  class Url_Cms_Finance_EAcno < AppBase

    before do
      login_required!
      # 这里的接口都是给入驻商户用的
      halt_err :not_tenant unless curr_merchant&.tenant_merchant?
      # 未开好户的状态无法使用这里的接口
      halt_err :state_error if curr_merchant.direct_before.try(:state) != 0
    end

    # 查询电子账户基本信息
    post '/basic_info' do
      resp = RybUtils.basic_info(curr_merchant)
      if resp[:code] == 'DS00000'
        halt_ok data: resp.under_keys
      else
        halt_err msg: resp[:message]
      end
    end

    # 电子账户资产信息查询
    # {
    #   "TotalBalance"=>"0.00", 
    #   "AvailableBalance"=>"0.00", 
    #   "AcState"=>"0", 
    #   "ProdTotalAmount"=>"30100.00", 
    #   "AssetsMap"=>
    #   "{\"KSB\":{\"ProdAmount\":0.00,\"ProdAvailableShare\":0.00,\"ProdFreezeShare\":0.00,\"ProdOtaAmount\":0.00,\"ProdPayedProfit\":0.00,\"ProdShare\":0.00},
    #   \"RYB\":{\"ProdAmount\":30100.00,\"ProdAvailableShare\":30100.00,\"ProdFreezeShare\":0.00,\"ProdOtaAmount\":0.00,\"ProdPayedProfit\":0.00,\"ProdShare\":30100.00}}", 
    #   "message"=>"success", 
    #   "ChannelJnlNo"=>"62169220181022150007119993040000", 
    #   "ProdTotalOtaAmount"=>"0.00", 
    #   "FreezeBalance"=>"0.00"
    # }
    post '/acc_assets_qry' do
      resp = RybUtils.acc_assets_qry(curr_merchant)
      if resp[:code] == 'DS00000'
        data = resp.under_keys
        data[:assets_map] = Json(data[:assets_map])[:RYB].under_keys
        halt_ok data: data
      else
        halt_err msg: resp[:message]
      end
    end

    # 电子账户交易明细查询
    post '/trans_qry' do
      doc = {
        BeginDate: @t[:begin_date],
        EndDate: @t[:end_date],
        BeginNumber: @t[:begin_number],
        QueryNumber: @t[:query_number]
      }
      resp = RybUtils.trans_qry(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        list = Json(resp[:List]).map { |r| r.under_keys }
        halt_ok data: { total_count: resp[:TotalCount], list: list }
      else
        halt_err msg: resp[:message]
      end
    end

    # 交易密码变更
    post '/pwd_change' do
      doc = @t.slice(:message_task_id, :message_code, :old_pwd_result, :old_rand_jnl_no, :old_random, :new_pwd_result, :new_rand_jnl_no, :new_random, :new_pwd_result_confirm).camel_keys
      resp = RybUtils.pwd_change(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 交易密码重置申请
    post '/pwd_reset_req' do
      doc = {
        PhotoFront: Base64.encode64(open(@t[:a_side]){ |io| io.read }).gsub("\n", ''),
        PhotoBack: Base64.encode64(open(@t[:b_side]){ |io| io.read }).gsub("\n", ''),
        PhotoHold: Base64.encode64(open(@t[:c_side]){ |io| io.read }).gsub("\n", ''),
        MessageTaskId: @t[:message_task_id],
        MessageCode: @t[:message_code]
      }
      resp = RybUtils.pwd_reset_req(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 交易密码重置
    post '/pwd_reset' do
      doc = @t.slice(:message_task_id, :message_code, :request_message_code, :pwd_result, :pwd_result_confirm, :rand_jnl_no, :random).camel_keys
      resp = RybUtils.pwd_change(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 手机号变更(原手机号可以收到短信)
    post '/phone_change' do
      doc = @t.slice(:message_task_id, :message_code, :new_mobile_phone, :new_message_task_id, :new_message_code, :pwd_result, :rand_jnl_no, :random).camel_keys
      resp = RybUtils.phone_change(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 手机号变更(原手机号不能收到短信)
    post '/phone_reset' do
      doc = @t.slice(:new_mobile_phone, :new_message_task_id, :new_message_code, :pwd_result, :rand_jnl_no, :random).camel_keys
      doc[:PhotoFront] = Base64.encode64(open(@t[:a_side]){ |io| io.read }).gsub("\n", '')
      doc[:PhotoBack] = Base64.encode64(open(@t[:b_side]){ |io| io.read }).gsub("\n", '')
      doc[:PhotoHold] = Base64.encode64(open(@t[:c_side]){ |io| io.read }).gsub("\n", '')
      resp = RybUtils.phone_reset(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 变更绑定卡
    post '/bind_card_change' do
      doc = @t.slice(:message_task_id, :message_code, :pwd_result, :rand_jnl_no, :random, :t_ac_no).camel_keys
      resp = RybUtils.bind_card_change(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 非零资产变更绑定卡申请发起
    post '/bind_card_change_req' do
      doc = @t.slice(:message_task_id, :message_code, :pwd_result, :rand_jnl_no, :random, :t_ac_no).camel_keys
      doc[:PhotoFront] = Base64.encode64(open(@t[:a_side]){ |io| io.read }).gsub("\n", '')
      doc[:PhotoBack] = Base64.encode64(open(@t[:b_side]){ |io| io.read }).gsub("\n", '')
      doc[:PhotoHold] = Base64.encode64(open(@t[:c_side]){ |io| io.read }).gsub("\n", '')
      resp = RybUtils.bind_card_change_req(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

    # 根据审核结果变更绑定卡
    post '/bind_card_change_by_approval' do
      doc = @t.slice(:message_task_id, :message_code, :request_message_code, :pwd_result, :rand_jnl_no, :random, :t_ac_no).camel_keys
      resp = RybUtils.bind_card_change_by_approval(curr_merchant, doc)
      if resp[:code] == 'DS00000'
        halt_ok
      else
        halt_err msg: resp[:message]
      end
    end

  end
end
