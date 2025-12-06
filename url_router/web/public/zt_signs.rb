# frozen_string_literal: true

module Ns
  class Url_Web_Public_ZtSigns < AppBase

    # 获取上传图片的接口 苏宁
    get '/:mid/snb_single_token' do |mid|
      m = Merchant.find(mid)
      # 苏宁签约完成，直接借用同一个err_Zmsg
      halt_err :sign_three_completed if m.dig(:snb_info, :acctNbr) # 已获取子账号，不允许再调
      p = {
        cb_body: {
          zt:           '$(x:zt)',
          snb:          '$(x:snb)',
          key:          '$(key)',
          mime_type:    '$(mimeType)'
        },
        cb_url:  MyEnv.https_prefix + WEB_NOTIFY_PATH[:single_qiniu]
      }
      halt_ok data: Qiniu.upload_token_with_cb(**p)#, debug_doc: p[:cb_body]
    end

    # 获取商户信息 苏宁
    get '/:mid/snb' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_three_completed if m.dig(:snb_info, :acctNbr)
      halt_ok data: m
    end

    # 修改商户信息
    put '/:mid/snb' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_one_completed if m.dig(:snb_info, :acctNbr)
      @t.extract!(:parent_id, :status, :cmbc_config, :cmbc_info, :zxzb_config, :zxzb_info, :ddsyt_config, :ddsyt_info, :snb_config, :snb_info, :stzj_info, :skt_info, :skt_info, :zt_info) # 过滤掉不能修改的参数
      m.update! @t.to_mg_dot

      halt_ok
    end

    # 获取上传图片的接口
    get '/:mid/single_token' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_three_completed if m.dig(:zt_info, :zt_sign_three) # 三步走完，不允许再调
      p = {
        cb_body: {
          zt:           '$(x:zt)',
          snb:          '$(x:snb)',
          key:          '$(key)',
          mime_type:    '$(mimeType)'
        },
        cb_url:  MyEnv.https_prefix + WEB_NOTIFY_PATH[:single_qiniu]
      }
      halt_ok data: Qiniu.upload_token_with_cb(**p)#, debug_doc: p[:cb_body]
    end

    # 获取中投进件url
    post '/:mid/zt_sign_url' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_three_completed if m.dig(:zt_info, :zt_sign_three) # 进过件的，不让再次进件
      m.partial_update(
        'zt_info.redirect_type' => @t[:redirect_type],
        'zt_info.redirect_path' => @t[:redirect_path],
        'zt_info.notify_url' => @t[:notify_url],
      )
      halt_ok data: MyEnv.config[:mch_domain_url] + '/mobile/zt_sign_confirm?merchant_id=' + m.id
    end

    # 获取商户信息
    get '/:mid' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_three_completed if m.dig(:zt_info, :zt_sign_three)
      halt_ok data: m
    end

    # 修改商户信息
    put '/:mid' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_one_completed if m.dig(:zt_info, :zt_sign_one)
      @t.extract!(:parent_id, :status, :cmbc_config, :cmbc_info, :zxzb_config, :zxzb_info, :ddsyt_config, :ddsyt_info, :snb_config, :snb_info, :stzj_info, :skt_info, :skt_info, :zt_info) # 过滤掉不能修改的参数
      m.update! @t.to_mg_dot

      halt_ok
    end

    # 中投进件
    post '/:mid/zt_sign_one' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_one_completed if m.dig(:zt_info, :zt_sign_one) # 进过件的，不让再次进件

      halt_ok ZtSignUtils.zt_sign_one(m)
    end

    # 中投绑卡
    post '/:mid/zt_sign_two' do |mid|
      m = Merchant.find(mid)
      d = m.bank_cards.create! @t
      halt_err :sign_two_completed if m.dig(:zt_info, :zt_sign_two) # 绑过卡，不能再次绑卡
      halt_err :sign_one_incomplete unless m.dig(:zt_info, :zt_sign_one) # 未达到要求，报错
      halt_ok ZtSignUtils.zt_sign_two(m, d)
    end

    # 中投签约
    post '/:mid/zt_sign_three' do |mid|
      m = Merchant.find(mid)
      halt_err :sign_three_completed if m.dig(:zt_info, :zt_sign_three) # 签过约，不能再次签约
      halt_err :sign_two_incomplete unless m.dig(:zt_info, :zt_sign_two) # 未达到要求，报错

      m.update!(status: 2)
      halt_ok data: ZtSignUtils.zt_sign_three(m, @t[:weburl])
    end

  end
end
