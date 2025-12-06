# frozen_string_literal: true

module Ns
  class Url_Web_Public < AppBase

    # 苏宁的联行号查询
    get '/snb_bank_code' do
      m = Merchant.find(params[:merchant_id])
      pm = m.tenant_merchant? ? m.platform_merchant : m
      transCode = 'snb.inter.bank.number.query'
      payload = {
        merchantId: pm[:snb_config][:merchant_no], # 商户编号
        limit: params[:page_size], # 最大100
        offset: params[:page_no],
        cityCode: params[:city_code],
        bankCategoryCode: params[:bank_category_code],
        bankCode: params[:bank_code],
        keyword: params[:keyword],
      }.compact_blank
      result = SnbUtils.req(transCode, payload, pm)
      if result[:ret]
        halt_ok data: { count: result[:payload][:totalr], list: result[:payload][:list] }
      else
        halt_ok :snb_code_query_err, msg: result[:errmsg]
      end
    end

    # 创建入驻商户（房地产用）
    post '/create_tenant_merchant' do
      # 20190529 add 入驻商户时默认给 5: 经销商，其他的验证必填
      @t[:role_id] = 5 if @t[:role_id].blank?
      d = TenantMerchant.create! @t
      d.add_manager
      if d[:status].to_i == 5
        # 订单收银台子账号
        if d.ddsyt_setup_account_condition?
          DdsytUtils.open_acc(d)
          if (t = d.platform_merchant.dig(:ddsyt_config, :ecp_bank_branch)).present?
            d.update 'ddsyt_info.ecp_bank_branch' => t
            d.reload #note: 否则数据不会刷新。as_json也不会。
          end
        end
        # 自动开通民生帐户
        if d.cmbc_setup_account_condition?
          CmbcUtils.test001(d)
          if (t = d.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
            d.update 'cmbc_info.ecp_bank_branch' => t
            d.reload #note: 否则数据不会刷新。as_json也不会。
          end
        end
      end
      halt_ok data: d
    end

    # pos用户和入驻绑定（房地产用）
    post '/pos_bind_merchant' do
      u = User::PosUser.find(@t[:user_id])
      mid = @t[:merchant_id]
      MerchantUserBinding.find_or_create_by(merchant_id: mid, user_id: u.id)
      u.update(curr_merchant_id: mid)
      halt_ok
    end

    # 通过sn获取终端号
    get '/termno' do
      tr = TermReport.where(sn: params[:sn]).first
      halt_ok data: tr.try(:id_desc)
    end

    # 查询绑定码所带的信息
    get '/binding_code' do
      bc = BindingCode.where(id: params[:code]).first
      halt_ok data: bc
    end

    # 公用商户信息搜索
    post '/merchants_search' do
      m = PlatformMerchant.find(params[:merchant_id])
      if @t[:parent_id].present?
        parent_id = @t.delete(:parent_id)
        m = m.descendants.find(parent_id)
      end
      merchants = m.descendants.can_use
      regex = @t.delete(:regex)
      if regex.present?
        merchants = merchants.or(
          { 'business.short_name' => /#{ regex }/ },
          { 'owner.name' => /#{ regex }/ },
          { partner_mch_id: /#{ regex }/ },
          { _id: /#{ regex }/ }
        )
      end
      merchants = merchants.where(level_code: m.next_regexp(params[:level].to_i)) if params[:level].present?
      halt_ok data: merchants.where(@t).limit(100).desc(:sort, :created_at).map{ |mch| { _id: mch.id, short_name: mch.dig(:business, :short_name), fixed_fee: mch.try(:fixed_fee), sort: mch[:sort] } }
    end

    # 精准匹配商户，供平台码支付，取id
    post '/merchant_match' do
      pm = PlatformMerchant.find(params[:merchant_id])
      tm = pm.descendants.can_use.where('owner.name' => @t[:owner_name], 'owner.mobile' => @t[:owner_mobile]).first
      halt_ok data: tm
    end

    # 查询相关的关联商户
    get '/related_merchants' do
      m = TenantMerchant.find(params[:merchant_id])
      halt_ok data: Merchant.in(_id: m.related_merchant_ids).map{ |mch| { _id: mch.id, short_name: mch.dig(:business, :short_name) } }
    end

    # 根据信息查询是否有入驻商户
    post '/exist_tenant' do
      pm = Merchant.find(@t[:platform_merchant_id])
      m = pm.descendants.where({ 'business.short_name' => @t[:short_name], 'owner.idcard_num' => @t[:idcard_num], 'owner.mobile' => @t[:mobile] }).first
      halt_ok data: (m.present? ? m.id : nil)
    end

    # 入驻商户查询未结清账单
    post '/tenant_uncleared_credit_orders' do
      m = Merchant.find(params[:merchant_id])
      halt_err :not_tenant unless m.tenant_merchant?
      cos = CreditOrder.includes(:merchant).where(merchant_id: m.id, status: -1).where(@t || {})
      halt_ok data: cos.asc(:expire_at).map{ |co|
        co.as_json + {
          merchant_info: {
            owner_name: co.merchant.dig(:owner, :name),
            owner_idcard_num: co.merchant.dig(:owner, :idcard_num),
          }
        }
      }
    end

    # 查询某个商户所有的
    get '/auth_users' do
      halt_ok data: AuthUser.where(merchant_id: params[:merchant_id], audit_status: nil)
    end

    # 查询某个商户的层级结构
    get '/internal_names' do
      m = Merchant.find(params[:merchant_id])
      names = m.internal_parents.all.sort{ |x, y| y[:level_code].length <=> x[:level_code].length }.map{ |mch| mch.dig(:business, :short_name) }
      names.unshift(m.dig(:business, :short_name))
      halt_ok data: names
    end

    # 根据支付类型获取商户路由基本信息
    get '/pay_route' do
      q = params.slice(:pay_type, :merchant_id)
      m = Merchant.find(q[:merchant_id])
      pr = PayRoute.enabled.where(q).sample
      if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
        q[:merchant_id] = m[:platform_merchant_id]
        pr = PayRoute.enabled.where(q).sample
      end

      if pr.nil?
        halt_err :no_route_err
      else
        halt_ok data: pr.slice(:_id, :_type, :settle_rate, :is_out_fee, :single_trade_fee)
      end
    end

    # 查询商户的预设金额及一些简单的配置，不返回全部
    get '/merchant_config' do
      mc = MerchantConfig.where(merchant_id: params[:merchant_id]).first
      halt_ok data: mc.slice(:preset_fee, :merchant_entry_audit)
    end

    # 根据提现类型获取提现路由基本信息
    get '/withdraw_route' do
      q = params.slice(:withdraw_type, :merchant_id)
      wr = WithdrawRoute.enabled.where(q).sample
      if wr.nil?
        halt_err :withdraw_route_empty
      else
        halt_ok data: wr.slice(:_id, :is_percent, :withdraw_fee)
      end
    end

    # 云卓的对账单通知
    post '/yzs/bill_file' do
      yz_bills = "/js/websites/data/yz_bills/#{ Date.current.yesterday.strftime('%Y%m%d') }.csv"
      FileUtils.copy(@t[:bill_file][:tempfile], yz_bills)

      content_type :json
      halt 'SUCCESS'
    end

    # 清除商户公钥缓存
    get '/clear_pkey_cache' do
      if params[:merchant_id].present?
        Merchant::PUB_KEYS_CACHE[params[:merchant_id]] = nil
      else
        Merchant::PUB_KEYS_CACHE = {}
      end
      halt_ok
    end

    # 产生新的err_msg
    get '/generate_err_msg' do
      halt_err params[:err_msg]
    end

    # 清除err_msg
    get '/clear_err_msg' do
      if params[:all].present?
        JS_APP[:err_msg] = nil
      end
      halt_ok
    end

    # 获取商户的基本信息
    get '/shorter' do
      m = Merchant.find(params[:merchant_id])

      halt_ok data: { merchant_id: m._id, merchant_name: m.dig(:business, :short_name), full_name: m.dig(:corporate, :full_name), role_id: m[:role_id] }
    end

    # 获取商户的cmbc_info
    get '/cmbc_info' do
      m = Merchant.find(params[:merchant_id])

      halt_ok data: { merchant_id: m.id, cmbc_info: m[:cmbc_info] }
    end

    # 获取支付的入驻商户或者普通商户的费率
    post '/merchant_fee_rate' do
      m = Merchant.find(params[:merchant_id])

      halt_ok data: m.pay_rates(@t[:pay_type])[:tenant_settle_rate]
    end

    # 获取公众号openid
    aget '/rec_openid' do
      async_mp_auth(params[:code], params[:pm_id], params[:appid])

      callback do |http|
        r = Json(http.response)
        if r[:errcode]
          halt_err msg: r[:errmsg]
        else
          halt_ok data: r[:openid]
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # 获取公众号openid，昵称，头像
    aget '/rec_userinfo' do
      async_mp_auth(params[:code], params[:pm_id], params[:appid])

      callback do |http|
        r = Json(http.response)
        if r[:errcode]
          halt_err msg: r[:errmsg]
        else
          url = "https://api.weixin.qq.com/sns/userinfo?access_token=#{ r[:access_token] }&openid=#{ r[:openid] }&lang=zh_CN"
          resp = Json(HTTParty.get(url).body)
          halt_ok data: {
            openid: r[:openid],
            nick_name: resp[:nickname],
            avatar_url: resp[:headimgurl],
          }
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # 获取小程序openid
    aget '/rec_mini_openid' do
      async_minipg_auth(params[:code], params[:pm_id], params[:appid])

      callback do |http|
        r = Json(http.response)
        if r[:errcode]
          halt_err msg: r[:errmsg]
        else
          halt_ok data: { openid: r[:openid], session_key: r[:session_key], unionid: r[:unionid] }
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # 获取支付宝小程序user_id
    aget '/rec_ali_mini_user_id' do
      async_alipay_minipg_auth(params[:code])

      callback do |http|
        r = Json(http.response)
        if r[:error_response]
          halt_err msg: r[:error_response][:msg] + ',' + r[:error_response][:sub_msg]
        else
          halt_ok data: r[:alipay_system_oauth_token_response][:user_id]
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

    # 获取微信access_token
    aget '/mp_access_token' do
      app_config = AppConfig.get_config(params[:subject], 2)
      app_config = { appid: 'wx26a0ffd6bfa99df7', secret: 'e1ce63028aa86c8bea7992cadf72608d' } unless app_config
      if app_config[:appid] == 'wx26a0ffd6bfa99df7'
        halt_ok data: SysConfig.first[:access_token]
      elsif app_config[:appid] == 'wx0aa3362326db7baf'
        halt_ok data: SysConfig.first[:access_token_snb]
      else
        mp_token
        callback do |http|
          r = Json(http.response)
          if r[:errcode]
            halt_err msg: r[:errmsg]
          else
            halt_ok data: r[:access_token]
          end
        end

        errback do |debug_doc|
          halt_err :wechat_fail, debug: debug_doc
        end
      end
    end

    MINI_QRCODE_URL = 'https://api.weixin.qq.com/wxa/getwxacodeunlimit?access_token=%{token}'
    # 获取小程序二维码
    aget '/mini_qrcode' do
      mini_token(params[:pm_id])
      callback do |http|
        r = Json(http.response)
        if r[:errcode]
          halt_err msg: r[:errmsg]
        else
          # halt_ok data: r[:access_token]
          qrcode_url = format(MINI_QRCODE_URL, token: r[:access_token])
          doc = {
            scene: params[:scene],
            page: 'pages/login/login',
            width: 200
          }
          resp = HTTParty.post(qrcode_url, body: doc.to_json).body
          halt_ok data: Base64.encode64(resp)
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # 获取小程序二维码
    apost '/mini_qrcode' do
      mini_token(params[:pm_id])
      callback do |http|
        r = Json(http.response)
        if r[:errcode]
          halt_err msg: r[:errmsg]
        else
          # halt_ok data: r[:access_token]
          qrcode_url = format(MINI_QRCODE_URL, token: r[:access_token])
          doc = {
            scene: @t[:scene],
            page: @t[:page],
            width: 200
          }
          resp = HTTParty.post(qrcode_url, body: doc.to_json).body
          halt_ok data: Base64.encode64(resp)
        end
      end

      errback do |debug_doc|
        halt_err :wechat_fail, debug: debug_doc
      end
    end

    # 发送模板消息 test
    apost '/send_info' do
      access_token = SysConfig.first[:access_token]
      url = "https://api.weixin.qq.com/cgi-bin/message/template/send?access_token=#{ access_token }"
      doc = {
        touser: "oRXdVs59x_E6nVTBHXHkuSjsNVKw",
        template_id: "0lucVEjvClaNjZlYSmsHNi_Dp_cpwucr5OhOEGujNBE",
        # url: MyEnv.config[:mch_domain_url] + '/refund_notice?oper_auth_id=111',
        # miniprogram: {
        #   appid: 'wxaddb65bc55bd41de',
        #   # pagepath: "index?foo=bar"
        # },
        data: {
          first: {
             value: "恭喜你购买成功！",
             color: "#173177"
          },
          keyword1: {
            value: "100.00",
            color: "#173177"
          },
          keyword2: {
            value: "zxxxx",
            color: "#173177"
          },
          remark: {
            value: "确实已经付款了哦",
            color: "#173177"
          }
        }
      }
      result = HTTParty.post(url, body: doc.to_json)

      halt_ok data: result
    end

    # 生成ccb对账单 test
    get '/write_ccb' do
      w_date = Date.parse(params[:w_date])
      PooulDailyBillDetail::Ccb.of_date(w_date).where(out_trade_id: nil).delete
      UpstreamDailyBill::Ccb.wirte_bill(w_date)

      halt_ok
    end

    # 生成summary test
    get '/write_summary' do
      w_date = Date.parse(params[:w_date])
      PooulDailyBillSummary.make_bills(w_date)

      halt_ok
    end

    # https://api-dev.pooul.com/web/public/test_ecp_trans
    post '/test_ecp_trans' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      Debug.log(title: 'test_ecp_trans', merchant_id: curr_mid)
      pm = curr_merchant
      now = Time.now
      data = {
        draweeAccNo: @t[:draweeAccNo],
        draweeAccName: @t[:draweeAccName],
        tranAmount: @t[:tranAmount],
        payeeAccNo: @t[:payeeAccNo],
        payeeAccName: @t[:payeeAccName],
        postscript: @t[:postscript],
        # summary: '',
        testEnv: @t[:testEnv] # UAT/VER
      }
      reqSeq = nonce_str32
      doc = {
        transCode: 'speremitTest', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: reqSeq, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        productCode: '10030011', # 需要去要下产品编码
        systemCode: '734', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: CmbcUtils.sign(data, pm),
        body: CmbcUtils.encrypt(data)
      }
      Debug.log(title: 'ecp_trans_url', url: pm[:cmbc_config][:ecp_url], reqSeq: reqSeq)
      if pm[:cmbc_config][:ecp_pfx]
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc, p12: File.read(PFX_FILE % pm.id), p12_password: pm.cmbc_config[:pfx_pwd])
      else
        response = HTTParty.post(pm[:cmbc_config][:ecp_url], body: doc)
      end
      resp = JSON.parse(response.body)
      if resp['respStatus'] == 'S'
        body = CmbcUtils.decrypt(resp['body'], pm)
        if CmbcUtils.verify(resp['sgntr'], body)
          halt_ok data: JSON.parse(body)
        else
          halt_ok data: JSON.parse(body)
        end
      else
        halt_ok data: resp
      end
    end

    # https://api-dev.pooul.com/web/public/test_zxzb_trans
    post '/test_zxzb_trans' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      pm = curr_merchant
      now = Time.now
      data = {
        draweeAccNo: @t[:draweeAccNo],
        draweeAccName: @t[:draweeAccName],
        tranAmount: @t[:tranAmount],
        payeeAccNo: @t[:payeeAccNo],
        payeeAccName: @t[:payeeAccName],
        postscript: @t[:postscript],
        # summary: '',
        testEnv: @t[:testEnv] # UAT/VER
      }
      reqSeq = nonce_str32
      doc = {
        transCode: 'speremitTest', # 交易码
        transType: '000010', # 交易业务类型，固定000010
        version: '02',
        reqSeq: reqSeq, # 请求方流水号
        reqTime: now.strftime('%Y%m%d%H%M%S%L'),
        transDate: now.strftime('%Y%m%d'),
        transTime: now.strftime('%H%M%S%L'),
        charset: 'UTF-8',
        merchantNum: pm.zxzb_config[:ecp_merchant_num],
        productCode: '', # 需要去要下产品编码
        systemCode: '911', # 系统编号
        remark: '',
        reserve: '',
        reserve2: '',
        sgntr: ZxzbUtils.sign(data, pm),
        body: ZxzbUtils.encrypt(data)
      }
      if @t[:testEnv] == 'UAT'
        url = 'https://ecptest.cmbc.com.cn:10061/ecp/httpMhtInFwd'
      else
        url = 'https://ecptest.cmbc.com.cn:10060/ecp/httpMhtInFwd'
      end
      Debug.log(title: 'zxzb_trans_url', url: url, reqSeq: reqSeq)
      response = HTTParty.post(url, body: doc, p12: File.read(PFX_FILE % (pm.id + '_zxzb')), p12_password: pm.zxzb_config[:pfx_pwd])
      resp = JSON.parse(response.body)
      if resp['respStatus'] == 'S'
        body = ZxzbUtils.decrypt(resp['body'], pm)
        if ZxzbUtils.verify(resp['sgntr'], body)
          halt_ok data: JSON.parse(body)
        else
          halt_ok data: JSON.parse(body)
        end
      else
        halt_ok data: resp
      end
    end

    # https://api-dev.pooul.com/web/public/test_ddsyt_trans
    post '/test_ddsyt_trans' do
      halt_err :not_platform unless poc_merchant.platform_merchant?
      pm = poc_merchant
      now = Time.now
      data = {
        platformId: pm[:ddsyt_config][:ecp_merchant_num],
        merchantNo: pm[:ddsyt_config][:sign_no],
        draweeAccNo: @t[:payerAccNo] || '6226220121381155',
        draweeAccName: @t[:payerAccName] || '卞敏峰',
        tranAmount: @t[:tranAmount],
        payeeAccNo: @t[:payeeAccNo],
        payeeAccName: @t[:payeeAccName],
      }
      doc = { sign: DdsytUtils.sign(data, pm), body: data.to_json }
      puts '测试转账请求报文'
      puts doc
      params = {
        businessContext: DdsytUtils.encrypt(doc),
      }
      url = pm[:ddsyt_config][:ecp_url] + '/bill/transToSubAcct.do'
      response = HTTParty.post(url, body: params.to_json, verify: false, headers: { 'content-Type' => 'application/json' })
      resp = JSON.parse(response.body)
      if resp['gateReturnType'] == 'S'
        body = DdsytUtils.decrypt(resp['businessContext'], pm)
        body = JSON.parse(body)
        puts '测试转账返回报文'
        puts body
        if DdsytUtils.verify(body['sign'], body['body'])
          info = JSON.parse(body['body'])
          halt_ok msg: info.values.join(',')
        else
          halt_ok msg: '测试转账验签失败'
        end
      else
        halt_ok msg: '测试转账请求失败：' + [resp['gateReturnType'], resp['gateReturnMessage']].join(',')
      end
    end

  end
end
