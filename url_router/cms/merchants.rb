#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
#
module Ns
  class Url_Cms_Merchants < AppBase
    before do
      login_required!
    end

    # "merchant_type": #商户类型:
    # 0. 普尔瀚达(PooulMerchant)，
    # 1. 普通商户(CommMerchant)、
    # 2. 平台商户(PlatformMerchant)、
    # 3. 子商户(SubMerchant)、
    # 4. 代理商(AgentMerchant)、
    # 5. C端用户（付款人、消费者）(CustMerchant)
    # 创建商户
    MerType = {
        0 => PooulMerchant,
        1 => CommMerchant,
        2 => PlatformMerchant,
        3 => TenantMerchant,
        4 => PartnerMerchant,
        5 => CustMerchant,
        6 => GroupMerchant,
    }
    post '/?' do
      extract = @t.extract!(:status, :ecp_off, :user_info, :zt_sign_one) # status不允许修改
      ecp_off = extract[:ecp_off]
      user_info = extract[:user_info]
      # 去除商户简称空格
      @t[:business][:short_name].strip! if @t[:business][:short_name].present?
      # 去除法人姓名身份证空格
      @t[:owner][:name].strip! if @t[:owner][:name].present?
      @t[:owner][:idcard_num].strip! if @t[:owner][:idcard_num].present?
      # 必须要传short_name
      halt_err :business_short_name_cannot_blank if @t[:business][:short_name].blank?

      if curr_merchant&.tenant_merchant?
        @t.merge! merchant_type: 3, platform_merchant_id: curr_merchant[:platform_merchant_id]
      elsif curr_merchant&.platform_merchant?
        @t.merge! merchant_type: 3, platform_merchant_id: curr_merchant.id
      end

      @t[:status] = extract[:status] if @t[:merchant_type] == 3 && extract[:status] # 入驻商户需要控制status的输入

      # 20190529 add 入驻商户时默认给 5: 经销商，其他的验证必填
      if @t[:merchant_type] == 3 && @t[:role_id].blank?
        @t[:role_id] = 5
      elsif @t[:role_id].blank?
        halt_err :role_empty
      end

      # 20200915 add 入驻商户时默认给 false
      if @t[:merchant_type] == 3 && @t[:business_type].blank?
        @t[:business_type] = false
      end

      if @t[:parent_id].blank?
        # 20200915 add 无parent_id报错
        halt_err :parent_id_err
        # pooul_user_only!
        # d = PooulMerchant.create! @t.except(:merchant_type)
        # curr_user.update(curr_merchant_id: d.id)
        # # 将该用户绑定为此商户的超级管理员
        # MerchantUserBinding.create! merchant_id: d.id, user_id: curr_uid
      else

        halt_err :wrong_merchant_type unless @t[:merchant_type].in? 1..6
        k = MerType[@t.delete(:merchant_type)]
        pm = Merchant.find @t[:parent_id]

        # 20200925 add 所有类型商户都要校验密码格式，可以不传
        halt_err :password_format_err if user_info.to_h[:password].present? && !(PasswordRegexp.match(user_info.to_h[:password]))
        # 20200925 add 用户名部分也要校验
        halt_err :user_name_format_err if user_info.to_h[:user_name].present? && !(UserNameRegexp.match(user_info.to_h[:user_name]))

        if pm.root_merchant?
          login_required!
          halt_err :TenantMerchant_not_allowed if k == TenantMerchant
          d = k.create! @t

          unless curr_user.pooul?
            curr_user.update(curr_merchant_id: d.id)
            MerchantUserBinding.create! merchant_id: d.id, user_id: curr_uid
          end

        elsif @t[:parent_id].in?(curr_merchant.descendant_ids << curr_mid)
          privs_required! curr_mid, 'Merchant/c', :desc_privs
          d = k.create! @t
          d.add_manager(user_info)
        else
          halt_err :invalid_parent_id
        end

      end

      # 中投进件
      if extract[:zt_sign_one]
        ZtSignUtils.zt_sign_one(d)
      end

      # 生态资金管家子账号
      if d.stzj_setup_account_condition? && ecp_off.blank?
        StzjUtils.open_acc(d)
        d.reload #note: 否则数据不会刷新。as_json也不会。
      end
      # 收款通子账号
      if d.skt_setup_account_condition? && ecp_off.blank?
        SktUtils.open_acc(d)
        if (t = d.platform_merchant.dig(:skt_config, :ecp_bank_branch)).present?
          d.update 'skt_info.ecp_bank_branch' => t
          d.reload #note: 否则数据不会刷新。as_json也不会。
        end
      end
      # 订单收银台子账号
      if d.ddsyt_setup_account_condition? && ecp_off.blank?
        DdsytUtils.open_acc(d)
        if (t = d.platform_merchant.dig(:ddsyt_config, :ecp_bank_branch)).present?
          d.update 'ddsyt_info.ecp_bank_branch' => t
          d.reload #note: 否则数据不会刷新。as_json也不会。
        end
      end
      # 直销账簿子账号
      if d.zxzb_setup_account_condition? && ecp_off.blank?
        ZxzbUtils.open_acc(d)
        if (t = d.platform_merchant.dig(:zxzb_config, :ecp_bank_branch)).present?
          d.update 'zxzb_info.ecp_bank_branch' => t
          d.reload #note: 否则数据不会刷新。as_json也不会。
        end
      end
      # 自动开通民生帐户
      if d.cmbc_setup_account_condition? && ecp_off.blank?
        CmbcUtils.test001(d)
        if (t = d.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
          d.update 'cmbc_info.ecp_bank_branch' => t
          d.reload #note: 否则数据不会刷新。as_json也不会。
        end
      end

      halt_ok data: d
    end

    # 前端判断是否需要展示子账号这一列
    get '/account_cond' do
      d = PlatformMerchant.where(id: params[:merchant_id]).first
      halt_ok data: d.present? && d.setup_account_condition?
    end

    # 新增承租人汇总，用于租赁项目
    get '/add_summary' do
      halt_ok data: {
        merchant_count: curr_merchant.descendants.where(status: 5).count,
        curr_month_add_merchant_count: curr_merchant.descendants.where(status: 5, :created_at.gte => Date.today.at_beginning_of_month.beginning_of_day, :created_at.lte => Date.today.at_end_of_month.end_of_day).distinct(:_id).count,
        last_month_add_merchant_count: curr_merchant.descendants.where(status: 5, :created_at.gte => Date.today.last_month.at_beginning_of_month.beginning_of_day, :created_at.lte => Date.today.last_month.at_end_of_month.end_of_day).distinct(:_id).count,
        today_add_merchant_count: curr_merchant.next_two_level.where(status: 5, :created_at.gte => Date.today.beginning_of_day, :created_at.lte => Date.today.end_of_day).distinct(:_id).count,
        yesterday_add_merchant_count: curr_merchant.next_two_level.where(status: 5, :created_at.gte => Date.yesterday.beginning_of_day, :created_at.lte => Date.yesterday.end_of_day).distinct(:_id).count,
      }
    end

    # 智伴智科需求，城市合伙人邀请下级入驻商户
    post '/invite_sub' do
      # 这个接口只允许创建入驻商户
      halt_err :wrong_merchant_type unless @t[:merchant_type] == 3

      k = MerType[@t.delete(:merchant_type)]
      parent = Merchant.find @t[:parent_id]
      # 父级只允许是入驻商户
      halt_err :invalid_parent_id unless parent.tenant_merchant?
      @t.merge!({ platform_merchant_id: parent.platform_merchant_id })

      d = k.create! @t
      MerchantUserBinding.create! merchant_id: d.id, user_id: curr_uid
      curr_user.update(curr_merchant_id: d.id)

      # 自动开通民生帐户
      if d.cmbc_setup_account_condition?
        CmbcUtils.test001(d)
      end

      if d.tenant_merchant? && (t = d.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
        d.update 'cmbc_info.ecp_bank_branch' => t
        d.reload #note: 否则数据不会刷新。as_json也不会。
      end

      halt_ok data: d
    end

    # 读取中投一级商户配置
    get '/:mid/zt_platconfig' do |mid|
      pooul_superuser_only!
      halt_ok data: Merchant.find(mid).merchant_config.slice(:zt_platmerid, :zt_platpfx, :zt_platpwd, :zt_bill_user, :zt_bill_pwd)
    end

    # 商户特殊配置
    put '/:mid/zt_platconfig' do |mid|
      pooul_superuser_only!
      m = Merchant.find(mid)
      halt_err :not_platform if !m.platform_merchant?
      mc = m.merchant_config
      mc = m.create_merchant_config.create(@t) unless mc
      mc.update @t.slice(:zt_platmerid, :zt_platpfx, :zt_platpwd, :zt_bill_user, :zt_bill_pwd)

      halt_ok
    end

    # 中投进件
    put '/:mid/zt_sign_one' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_err :sign_one_completed if m.dig(:zt_info, :zt_sign_one) # 进过件的，不让再次进件

      halt_ok ZtSignUtils.zt_sign_one(m)
    end

    # 中投签约
    post '/:mid/zt_sign_three' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_err :sign_three_completed if m.dig(:zt_info, :zt_sign_three) # 签过约，不能再次签约
      halt_err :sign_two_incomplete unless m.dig(:zt_info, :zt_sign_two) # 未达到要求，报错

      m.update!(status: 2)
      halt_ok data: ZtSignUtils.zt_sign_three(m, @t[:weburl])
    end

    # 中投更换绑定卡后认证新卡
    put '/:mid/zt_bankcard_verify' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_err :sign_three_incomplete unless m.dig(:zt_info, :zt_sign_three) # 未签约不需要更换
      halt_err :not_yet_submit_new_bank_card if m.dig(:zt_info, :bind_bank_card_id) == m.dig(:zt_info, :verify_bank_card_id) # 未提交新卡

      halt_ok ZtSignUtils.zt_bankcard_verify(m, @t)
    end

    # 中投开通条码支付
    put '/:mid/zt_open_barcodepay' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_err :sign_three_incomplete unless m.dig(:zt_info, :zt_sign_three) # 未签约不能开通

      halt_ok ZtSignUtils.zt_open_barcodepay(m, @t)
    end

    # 中投微信子商户配置
    put '/:mid/zt_wxpay_conf' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_err :sign_three_incomplete unless m.dig(:zt_info, :zt_sign_three) # 未签约不能进行配置
      halt_err :not_yet_open_barcodepay unless m.dig(:zt_info, :WEIXIN) # 未开通微信不能进行此配置

      halt_ok ZtSignUtils.zt_wxpay_conf(m, @t)
    end

    # 中投进件信息查询
    get '/:mid/zt_info' do |mid|
      pooul_user_only!
      m = Merchant.find(mid)

      halt_ok data: m[:zt_info]
    end

    # 中投修改渠道信息
    put '/:mid/chninfo' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      # halt_err :modify_forbidden if m.status != 5
      @t.extract!(:parent_id, :status, :cmbc_config, :cmbc_info, :zxzb_config, :zxzb_info, :ddsyt_config, :ddsyt_info, :snb_config, :snb_info, :stzj_config, :stzj_info, :skt_config, :skt_info) # 过滤掉不能修改的参数

      ret = ZtSignUtils.change_chninfo(m, @t)

      halt_ok ret
    end

    # 中投修改主体信息
    put '/:mid/merinfo' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      # halt_err :modify_forbidden if m.status != 5
      @t.extract!(:parent_id, :status, :cmbc_config, :cmbc_info, :zxzb_config, :zxzb_info, :ddsyt_config, :ddsyt_info, :snb_config, :snb_info, :stzj_config, :stzj_info, :skt_config, :skt_info) # 过滤掉不能修改的参数

      ret = ZtSignUtils.change_merinfo(m, @t)

      if ret[:code] == 0 && ret[:data][:modifystate] != '4'
        m.update! @t.to_mg_dot
      end
      halt_ok ret
    end

    # 中投修改基本信息
    put '/:mid/basicinfo' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      # halt_err :modify_forbidden if m.status != 5
      @t.extract!(:parent_id, :status, :cmbc_config, :cmbc_info, :zxzb_config, :zxzb_info, :ddsyt_config, :ddsyt_info, :snb_config, :snb_info, :stzj_config, :stzj_info, :skt_config, :skt_info) # 过滤掉不能修改的参数

      ret = ZtSignUtils.change_basicinfo(m, @t)

      if ret[:code] == 0
        m.update! @t.to_mg_dot
      end
      halt_ok ret
    end

    # 信息回填验证
    post '/:mid/change_verify' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)

      ret = ZtSignUtils.change_verify(m, @t)

      if ret[:code] == 0
        d = Debug.where(title: 'ztfz_change_merinfo_state_4', tranflow: @t[:tranflow])
        m.update! d[:param].to_mg_dot
      end
      halt_ok ret
    end

    # 微企付开通
    post '/:mid/wqf_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first

      r = WqfUtils.open(m, bc)

      halt_ok r
    end

    # 微企付创建开通跳转链接
    post '/:mid/wqf_open_links' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)

      r = WqfUtils.open_links(m)

      halt_ok r
    end

    # 微企付查询开通
    post '/:mid/wqf_open_query' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      halt_err(:wqf_is_completed, data: m) if m.dig(:wqf_info, :ent_id).present?

      r = WqfUtils.open_query(m)

      halt_ok r
    end

    # 微企付创建路由
    post '/:mid/wqf_route' do |mid|
      d = Merchant.find(mid)
      PayRoute::Wqf.create!(@t.slice(:settle_rate) + {
        merchant_id: mid,
        pay_type: ['wqf.h5', 'wqf.app'],
        settle_method: 1,
        speedy_account: true,
        channel_mch_id: d.dig(:wqf_info, :ent_id),
        ent_acct_id: d.dig(:wqf_info, :ent_acct_id),
        ent_name: d.dig(:wqf_info, :ent_name),
        bank_account_number_last4: d.dig(:wqf_info, :bank_account_number_last4),
      })
      halt_ok
    end

    # 查询分销易的信息
    get '/:mid/cmbc_config' do |mid|
      pooul_user_only!
      s = Merchant.find(mid)
      halt_ok data: s[:cmbc_config]
    end

    # 广州国药，回单中平台账户
    get '/:mid/cmbc_config_account' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      pm = m.tenant_merchant? ? m.platform_merchant : m
      account = pm.dig(:cmbc_config, :ecp_account_number)
      s = ''
      if account.present?
        (account.to_s.length - 4).times{ |i| s = s + '*' }
        s = s + account.to_s[-4..-1]
      end
      halt_ok data: s
    end

    # {
    #   "ecp_merchant_num":"",
    #   "ecp_private_key"""
    # }
    put '/:mid/cmbc_config' do |mid|
      # privs_required! mid, 'Merchant/k'
      pooul_superuser_only!
      s = Merchant.find(mid)

      ecp_pfx = @t.delete(:ecp_pfx)
      if ecp_pfx
        FileUtils.copy(ecp_pfx[:tempfile], (PFX_FILE % s.id))
        pkcs = OpenSSL::PKCS12.new File.read((PFX_FILE % s.id)), @t[:pfx_pwd]
        File.write((ECP_PRI_KEY % s.id), pkcs.key.export)
        File.write((ECP_PUB_CRT % s.id), pkcs.certificate.to_pem)
        @t[:ecp_pfx] = true
      end

      # s.set cmbc_config: (s[:cmbc_config] ||= {}).merge(@t)
      s.partial_update cmbc_config: @t

      if @t[:ecp_private_key]
        # 本服务器存一份
        fn = PKEY_FILE % s.id
        File.write(fn, @t[:ecp_private_key])
        # java加解密服务器存一份
        doc = { merchant_id: mid, content: @t[:ecp_private_key] }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/upload_sm2', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      halt_ok
    end

    # 查询直销账簿的信息
    get '/:mid/zxzb_config' do |mid|
      # pooul_user_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)
      halt_ok data: s[:zxzb_config]
    end

    # {
    #   "ecp_merchant_num":"",
    #   "ecp_private_key"""
    # }
    put '/:mid/zxzb_config' do |mid|
      # privs_required! mid, 'Merchant/k'
      # pooul_superuser_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)

      ecp_pfx = @t.delete(:ecp_pfx)
      if ecp_pfx
        FileUtils.copy(ecp_pfx[:tempfile], (PFX_FILE % (s.id + '_zxzb')))
        pkcs = OpenSSL::PKCS12.new File.read((PFX_FILE % (s.id + '_zxzb'))), @t[:pfx_pwd]
        File.write((ECP_PRI_KEY % (s.id + '_zxzb')), pkcs.key.export)
        File.write((ECP_PUB_CRT % (s.id + '_zxzb')), pkcs.certificate.to_pem)
        @t[:ecp_pfx] = true
      end

      # s.set cmbc_config: (s[:cmbc_config] ||= {}).merge(@t)
      s.partial_update zxzb_config: @t

      if @t[:ecp_private_key]
        # 本服务器存一份
        fn = PKEY_FILE % (s.id + '_zxzb')
        File.write(fn, @t[:ecp_private_key])
        # java加解密服务器存一份
        doc = { merchant_id: (s.id + '_zxzb'), content: @t[:ecp_private_key] }
        resp = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ecp/upload_sm2', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      halt_ok
    end

    # 查询订单收银台的信息
    get '/:mid/ddsyt_config' do |mid|
      # pooul_user_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)
      halt_ok data: s[:ddsyt_config]
    end

    # {
    #   "ecp_merchant_num":"",
    #   "ecp_private_key"""
    # }
    put '/:mid/ddsyt_config' do |mid|
      # privs_required! mid, 'Merchant/k'
      # pooul_superuser_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)

      s.partial_update ddsyt_config: @t

      if @t[:ecp_private_key]
        # 本服务器存一份
        fn = PKEY_FILE % (s.id + '_ddsyt')
        File.write(fn, @t[:ecp_private_key])
        # java加解密服务器存一份
        doc = { merchant_id: s.id, content: @t[:ecp_private_key] }
        resp = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/upload_sm2', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      halt_ok
    end

    # 查询收款通的信息
    get '/:mid/skt_config' do |mid|
      # pooul_user_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)
      halt_ok data: s[:skt_config]
    end

    # {
    #   "ecp_merchant_num":"",
    #   "ecp_private_key"""
    # }
    put '/:mid/skt_config' do |mid|
      # privs_required! mid, 'Merchant/k'
      # pooul_superuser_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)

      ecp_pfx = @t.delete(:ecp_pfx)
      if ecp_pfx
        FileUtils.copy(ecp_pfx[:tempfile], (PFX_FILE % (s.id + '_skt')))
        pkcs = OpenSSL::PKCS12.new File.read((PFX_FILE % (s.id + '_skt'))), @t[:pfx_pwd]
        File.write((ECP_PRI_KEY % (s.id + '_skt')), pkcs.key.export)
        File.write((ECP_PUB_CRT % (s.id + '_skt')), pkcs.certificate.to_pem)
        @t[:ecp_pfx] = true
      end

      # s.set cmbc_config: (s[:cmbc_config] ||= {}).merge(@t)
      s.partial_update skt_config: @t

      if @t[:ecp_private_key]
        # 本服务器存一份
        fn = PKEY_FILE % (s.id + '_skt')
        File.write(fn, @t[:ecp_private_key])
        # java加解密服务器存一份
        doc = { merchant_id: (s.id + '_skt'), content: @t[:ecp_private_key] }
        resp = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ddsyt/upload_sm2', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      halt_ok
    end

    # 查询苏宁的信息
    get '/:mid/snb_config' do |mid|
      # pooul_user_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)
      halt_ok data: s[:snb_config]
    end

    # {
    #   "ecp_merchant_num":"",
    #   "ecp_private_key"""
    # }
    put '/:mid/snb_config' do |mid|
      # privs_required! mid, 'Merchant/k'
      pooul_superuser_only!
      s = Merchant.find(mid)

      snb_p12 = @t.delete(:snb_p12)
      if snb_p12
        FileUtils.copy(snb_p12[:tempfile], (P12_FILE % s.id))
        pkcs = OpenSSL::PKCS12.new File.read((P12_FILE % s.id)), @t[:p12_pwd]
        @t[:snb_p12] = true
      end

      if @t[:set_null]
        s.update!(snb_config: nil)
      else
        s.partial_update snb_config: @t
      end

      halt_ok
    end

    # 查询苏宁生态资金管家的信息
    get '/:mid/stzj_config' do |mid|
      # pooul_user_only!
      halt_err :forbidden unless curr_user.pooul? || (curr_merchant.platform_merchant? && curr_mid == mid)
      s = Merchant.find(mid)
      halt_ok data: s[:stzj_config]
    end

    # {
    #   "ecp_merchant_num":"",
    #   "ecp_private_key"""
    # }
    put '/:mid/stzj_config' do |mid|
      # privs_required! mid, 'Merchant/k'
      pooul_superuser_only!
      s = Merchant.find(mid)

      s.partial_update stzj_config: @t

      halt_ok
    end

    # 个人开通苏宁子账簿
    put '/:mid/snb_personal_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?
      bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first

      privs_required! mid, 'Merchant/k'
      doc = SnbUtils.personal_open_acc(m, bc)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业开通苏宁子账簿
    put '/:mid/snb_corporate_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?
      bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first

      privs_required! mid, 'Merchant/k'
      doc = SnbUtils.corporate_open_acc(m, bc)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业开通苏宁子账簿，查询开户结果
    get '/:mid/open_query' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = SnbUtils.open_query(m)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业开通苏宁子账簿，打款金额验证
    post '/:mid/pay_check' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      halt_err :pay_check_condition_not_met if m.dig(:snb_info, :reqDate).blank?
      doc = SnbUtils.pay_check(m, @t[:fee])
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 个人账户变更银行卡
    post '/:mid/snb_personal_change_bc' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?
      bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first

      privs_required! mid, 'Merchant/k'
      doc = SnbUtils.personal_change_bc(m, bc)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_change_bc_err, msg: doc[:errmsg], data: m
      end
    end

    # 企业账户变更银行卡
    post '/:mid/snb_corporate_change_bc' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?
      bc = BankCard.where(merchant_id: m.id, _id: @t[:bank_card_id]).first

      privs_required! mid, 'Merchant/k'
      doc = SnbUtils.corporate_change_bc(m, bc)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        if doc[:payload][:transStatus].to_s != '01'
          halt_ok data: m
        else
          halt_ok :snb_change_bc_fail, msg: '变更失败', data: m
        end
      else
        halt_ok :snb_change_bc_err, msg: doc[:errmsg], data: m
      end
    end

    # 账户销户
    post '/:mid/snb_close' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.snb_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = SnbUtils.close(m)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :snb_close_err, msg: doc[:errmsg], data: m
      end
    end

    # 查询银企直连的信息
    get '/:mid/yq_config' do |mid|
      pooul_user_only!
      s = Merchant.find(mid)
      halt_ok data: s[:yq_config]
    end

    # {
    #     "auth_url": 'http://120.77.246.215:8082', # 客户配置银企直连访问的url
    #     "client_id": '2200003220', # 客户端id
    #     "user_id": '2200003220001', # 操作员id
    #     "user_password": '111111', # 操作员密码
    #     "acnt_no": '600033029', # 实体账户
    #     "acnt_name": '厦门测试2200003220' # 实体账户名
    # }
    # 此接口用于更新平台商户民生银企直连的配置信息，需要 merchnats/key 权限
    put '/:mid/yq_config' do |mid|
      privs_required! mid, 'Merchant/k'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      s = Merchant.find(mid)
      # s.set cmbc_config: (s[:cmbc_config] ||= {}).merge(@t)
      s.partial_update yq_config: @t

      halt_ok
    end

    CMBC_XML_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312"?>
      <CMBC header="100" version="100" security="none" lang="chs" trnCode="B2EVirtualAcctMngt">
        <requestHeader>
          <dtClient>%{curr_ts}</dtClient>
          <clientId>%{client_id}</clientId>
          <userId>%{user_id}</userId>
          <userPswd>%{user_password}</userPswd>
          <language>chs</language>
          <appId>nsbdes</appId>
          <appVer>201</appVer>
        </requestHeader>
        <xDataBody>
          <trnId>%{curr_ts2}</trnId>
          <cltcookie/>
          <insId>%{curr_ts2}</insId>
          <OperFlag>0</OperFlag>
          <AcNo>%{acnt_no}</AcNo>
          <VirtualAcNo>%{virtual_ac_no}</VirtualAcNo>
          <VirtualAcName>%{virtual_name}</VirtualAcName>
          <InitAmount>0</InitAmount>
          <ExceedLimit>0</ExceedLimit>
          <Inherit>0</Inherit>
          <AccrualFlag>1</AccrualFlag>
          <CreditRateType>0</CreditRateType>
          <CreditRate>0</CreditRate>
          <CreNum/>
          <CreditAmount1/>
          <CreditRate1/>
          <CreditAmount2/>
          <CreditRate2/>
          <CreditAmount3/>
          <CreditRate3/>
          <CreditAmount4/>
          <CreditRate4/>
          <CreditAmount5/>
          <CreditRate5/>
          <AccrualMode>0</AccrualMode>
          <DebitRateType/>
          <DebitRate/>
          <DebNum/>
          <DebitAmount1/>
          <DebitRate1/>
          <DebitAmount2/>
          <DebitRate2/>
          <DebitAmount3/>
          <DebitRate3/>
          <DebitAmount4/>
          <DebitRate4/>
          <DebitAmount5/>
          <DebitRate5/>
        </xDataBody>
      </CMBC>
    EOH
    # 使用此功能可以为入驻商户开通民生银企直连智能账簿子账号
    # {
    #     "virtual_ac_no":
    # }
    #
    # response:
    # {
    #     "CMBC" => {
    #                "trnCode" => "B2EVirtualAcctMngt",
    #               "security" => "none",
    #                   "lang" => "chs",
    #                 "header" => "100",
    #                "version" => "100",
    #         "responseHeader" => {
    #               "status" => {
    #                     "code" => "3229",
    #                 "severity" => "Error",
    #                  "message" => "账簿已存在"
    #             },
    #             "dtServer" => "2018-09-08 23:03:09",
    #               "dtDead" => nil,
    #             "language" => "chs"
    #         },
    #              "xDataBody" => {
    #             "trnId" => "20180908230300",
    #             "insId" => "20180908230300"
    #         }
    #     }
    # }
    put '/:mid/cmbc_yq' do |mid|
      privs_required! mid, 'Merchant/k'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_err :already_yq_enabled if m[:cmbc_yq].present?

      yq_config = m.platform_merchant[:yq_config]
      halt_err :yq_config_absence unless yq_config.present?

      # # #<Ns::PlatformMerchant _id: 7609332123096874
      # yq_config = Merchant.find('7609332123096874')[:yq_config]
      # @t = {
      #   virtual_ac_no: '121212'
      # }

      @t.merge!(virtual_num: yq_config[:acnt_no] + @t[:virtual_ac_no], virtual_name: yq_config[:acnt_name])

      cmbc_data = {curr_ts: Time.current.strftime('%F %T'), curr_ts2: Time.current.strftime('%Y%m%d%H%M%S')} +
        yq_config.symbolize_keys.slice(:client_id, :user_id, :user_password, :acnt_no) +
        @t.slice(:virtual_ac_no, :virtual_name)

      xml = format(CMBC_XML_TPL, cmbc_data.merge(virtual_name: m.business[:short_name]))
      url = CMBC_AUTH_URL_TMPL % yq_config[:auth_url]
      res = HTTParty.post url, body: xml.encode('GBK')
      r = Hash.from_xml res.body.sub('GB2312', 'GBK')#.encode(Encoding::UTF_8, Encoding::GB2312)

      if r.dig('CMBC', 'responseHeader', 'status', 'code') == '0'
        m.update cmbc_yq: @t
        halt_ok
      else
        Debug.log(title: 'cmbc_yq_open_account_err', ret: r)
        halt_ok data: r.dig('CMBC', 'responseHeader', 'status', 'code')
      end
    end

    CMBC_QUERY_XML_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312"?>
      <CMBC header="100" version="100" security="none" lang="chs" trnCode="qryDtl">
        <requestHeader>
          <dtClient>%{curr_ts}</dtClient>
          <clientId>%{client_id}</clientId>
          <userId>%{user_id}</userId>
          <userPswd>%{user_password}</userPswd>
          <language>chs</language>
          <appId>nsbdes</appId>
          <appVer>201</appVer>
        </requestHeader>
        <xDataBody>
          <trnId>%{curr_ts2}</trnId>
          <cltcookie/>
          <insId>%{curr_ts2}</insId>
          <AcNo>%{acnt_no}</AcNo>
          <VirtualAcNo>%{virtual_ac_no}</VirtualAcNo>
        </xDataBody>
      </CMBC>
    EOH

    get '/:mid/cmbc_yq' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/k'
      m = Merchant.find(mid)
      halt_err :already_yq_unenabled if m[:cmbc_yq].blank?

      yq_config = m.platform_merchant[:yq_config]
      halt_err :yq_config_absence unless yq_config.present?

      cmbc_data = {curr_ts: Time.current.strftime('%F %T'), curr_ts2: Time.current.strftime('%Y%m%d%H%M%S')} +
        yq_config.symbolize_keys.slice(:client_id, :user_id, :user_password, :acnt_no) +
        m[:cmbc_yq].symbolize_keys.slice(:virtual_ac_no)
      xml = format(CMBC_QUERY_XML_TPL, cmbc_data)
      url = CMBC_AUTH_URL_TMPL % yq_config[:auth_url]
      res = HTTParty.post url, body: xml.encode('GBK')
      r = Hash.from_xml res.body.sub('GB2312', 'GBK')#.encode(Encoding::UTF_8, Encoding::GB2312)

      if r.dig('CMBC', 'responseHeader', 'status', 'code') == '0'
        halt_ok
      else
        halt_ok data: r.dig('CMBC', 'responseHeader', 'status', 'code')
      end
    end

    CMBC_QUERT_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312"?>
      <CMBC header="100" version="100" security="none" lang="chs" trnCode="qryDtl">
        <requestHeader>
          <dtClient>%{curr_ts}</dtClient>
          <clientId>%{client_id}</clientId>
          <userId>%{user_id}</userId>
          <userPswd>%{user_password}</userPswd>
          <language>chs</language>
          <appId>nsbdes</appId>
          <appVer>201</appVer>
        </requestHeader>
        <xDataBody>
          <trnId>%{curr_ts2}</trnId>
          <cltcookie/>
          <acntNo>%{acnt_no}</acntNo>
          <dateFrom>%{date_start}</dateFrom>
          <dateTo>%{date_end}</dateTo>
          <startNo>%{start_no}</startNo>
          <endNo>%{end_no}</endNo>
          <typeCode>0</typeCode>
        </xDataBody>
      </CMBC>
    EOH

    # ?merchant_id=#{merchant_id，仅为平台商户编号}&date_start=#{起始日期，如：20180723，} ，如：20180723}&date_end=#{结束日期，如：20180724}&start_no=#{开始数字}&end_no=#{结束数字}
    # 查询平台商户在民生银行开通银企直连绑定的实体账户资金流水明细，此接口所需权限 bill/r，仅能查询开通民生银企直连的平台商户
    # 响应：
    # {
    #     "CMBC" => {
    #                "trnCode" => "qryDtl",
    #               "security" => "none",
    #                   "lang" => "chs",
    #                 "header" => "100",
    #                "version" => "100",
    #         "responseHeader" => {
    #               "status" => {
    #                     "code" => "EACI020",
    #                 "severity" => "Error",
    #                  "message" => "起始日期、结束日期之间不能超三个月"
    #             },
    #             "dtServer" => "2018-09-09 22:43:18",
    #               "dtDead" => nil,
    #             "language" => "chs"
    #         },
    #              "xDataBody" => {
    #                "trnId" => "20180909224035",
    #             "totalNum" => nil,
    #               "allNum" => nil,
    #              "dtlList" => "\n"
    #         }
    #     }
    # }
    get '/:mid/cmbc_yq_account' do |mid|
      #mid = 5906917150723877
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Bill/r'
      pm = Merchant.find(mid) #平台商户
      yq_config = pm[:yq_config]
      halt_err :yq_config_absence unless yq_config.present?

      cmbc_data = {curr_ts: Time.current.strftime('%F %T'), curr_ts2: Time.current.strftime('%Y%m%d%H%M%S')} +
        yq_config.symbolize_keys.slice(:client_id, :user_id, :user_password, :acnt_no) +
        params.slice(:date_start, :date_end, :start_no, :end_no)

      cmbc_data.symbolize_keys!

      cmbc_data[:date_start] = cmbc_data[:date_start].to_date.to_s
      cmbc_data[:date_end] = cmbc_data[:date_end].to_date.to_s


      xml = format(CMBC_QUERT_TPL, cmbc_data)
      url = yq_config[:auth_url] + '/eweb/b2e/connect.do'
      res = HTTParty.post url, body: xml.encode('GBK')
      r = Hash.from_xml res.body.sub('GB2312', 'GBK')#.encode(Encoding::UTF_8, Encoding::GB2312)

      app_raise(:cmbc_resp_err) unless r.dig('CMBC', 'responseHeader')

      if r.dig('CMBC', 'responseHeader', 'status', 'code') == '0'
        halt_ok data: r.dig('CMBC', 'xDataBody')
      else
        halt_err data: r.dig('CMBC', 'responseHeader', 'status')
      end
    end

    # 我们系统的老客户调用这个接口可以开通民生账户：
    # "cmbc_info": {
    #             "signStatus": "1",  #1 可转帐
    #             "fundAccName": "帝王洁具",
    #             "fundAcc": "9902000008192536"
    #         }
    put '/:mid/cmbc_ecp' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.test001(m)
      # 20190531 fix 没有更新入驻商户的支行信息
      if m.tenant_merchant? && (t = m.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
        m.update 'cmbc_info.ecp_bank_branch' => t
        m.reload #note: 否则数据不会刷新。as_json也不会。
      end
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 老客户调用此接口开通直销账簿
    put '/:mid/zxzb_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.zxzb_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = ZxzbUtils.open_acc(m)
      if m.tenant_merchant? && (t = m.platform_merchant.dig(:zxzb_config, :ecp_bank_branch)).present?
        m.update 'zxzb_info.ecp_bank_branch' => t
        m.reload #note: 否则数据不会刷新。as_json也不会。
      end
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 老客户调用此接口开通订单收银台
    put '/:mid/ddsyt_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.ddsyt_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = DdsytUtils.open_acc(m)
      if m.tenant_merchant? && (t = m.platform_merchant.dig(:ddsyt_config, :ecp_bank_branch)).present?
        m.update 'ddsyt_info.ecp_bank_branch' => t
        m.reload #note: 否则数据不会刷新。as_json也不会。
      end
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :ddsyt_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 老客户调用此接口开通收款通
    put '/:mid/skt_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.skt_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = SktUtils.open_acc(m)
      if m.tenant_merchant? && (t = m.platform_merchant.dig(:skt_config, :ecp_bank_branch)).present?
        m.update 'skt_info.ecp_bank_branch' => t
        m.reload #note: 否则数据不会刷新。as_json也不会。
      end
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :skt_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 更改子账号状态
    put '/:mid/fundacc_change_status' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.change_status(m, @t[:stat])
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 老客户调用此接口开通生态资金
    put '/:mid/stzj_open' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.stzj_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = StzjUtils.open_acc(m)
      m.reload #note: 否则数据不会刷新。as_json也不会。
      if doc[:ret]
        halt_ok data: m
      else
        halt_ok :stzj_open_err, msg: doc[:errmsg], data: m
      end
    end

    # 分销易销户接口
    delete '/:mid/cmbc_ecp' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.close(m)
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 直销账簿销户接口
    delete '/:mid/zxzb_close' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.zxzb_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = ZxzbUtils.close(m)
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 如果客户是已经开通分销易的，调用此接口从分销易查询他的虚账户信息
    get '/:mid/cmbc_ecp' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.test004(m)
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 分销易添加绑定卡
    put '/:mid/ecp_bind' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.bind(m, @t[:bank_card_id], @t[:bind_type])
      m.reload
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 为应收账单提前创建子账簿
    put '/:mid/generate_co_acc' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.generate_co_acc(m)
      if m.tenant_merchant? && (t = m.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
        m.update 'cmbc_co_info.ecp_bank_branch' => t
        m.reload #note: 否则数据不会刷新。as_json也不会。
      end
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 分销易修改信息接口，用来取消绑定卡
    put '/:mid/ecp_bind_cancel' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.cmbc_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = CmbcUtils.test003(m, @t[:bind_type])
      if m.tenant_merchant? && (t = m.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
        if @t[:bind_type].to_s == '1'
          m.update 'cmbc_info.ecp_bank_branch' => t
        else
          m.update 'cmbc_co_info.ecp_bank_branch' => t
        end
        m.reload #note: 否则数据不会刷新。as_json也不会。
      end
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 直销账簿绑定卡添加/修改/绑定
    put '/:mid/zxzb_bind' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      m = Merchant.find mid
      halt_err :condition_not_met unless m.zxzb_setup_account_condition?

      privs_required! mid, 'Merchant/k'
      doc = ZxzbUtils.bind(m, @t[:bank_card_id], @t[:bind_type], @t[:open_type])
      m.reload
      p = doc[:resp_doc]
      halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    end

    # 分销易修改信息接口，用来取消绑定卡
    # put '/:mid/ecp_bind_cancel' do |mid|
    #   m = Merchant.find mid
    #   halt_err :condition_not_met unless m.cmbc_setup_account_condition?

    #   privs_required! mid, 'Merchant/k'
    #   doc = CmbcUtils.test003(m, @t[:bind_type])
    #   if m.tenant_merchant? && (t = m.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
    #     if @t[:bind_type].to_s == '1'
    #       m.update 'cmbc_info.ecp_bank_branch' => t
    #     else
    #       m.update 'cmbc_co_info.ecp_bank_branch' => t
    #     end
    #     m.reload #note: 否则数据不会刷新。as_json也不会。
    #   end
    #   p = doc[:resp_doc]
    #   halt_ok p['respCode'], msg: "#{p['respCode']}, #{p['respDesc']}", data: m#, debug_doc: doc
    # end

    # 删除
    delete '/:mid' do |mid|
      # privs_required! mid, 'Merchant/d'
      pooul_superuser_only!
      Merchant.find(mid).destroy
      halt_ok
    end

    # 修改
    put '/:mid' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      halt_err :modify_forbidden if !(m.tenant_merchant?) && !(curr_user.pooul?) && m.status.in?([2, 4, 5])
      @t.extract!(:parent_id, :status, :cmbc_config, :cmbc_info, :zxzb_config, :zxzb_info, :ddsyt_config, :ddsyt_info, :snb_config, :snb_info, :stzj_config, :stzj_info, :skt_config, :skt_info) # 过滤掉不能修改的参数

      # 20200113 add 如果是有需要更改对应管理员账号的，传入old_doc
      # old_doc = @t.delete(:old_doc).to_h
      # if old_doc[:change_manage] && old_doc[:old_mobile].present?
      #   u = User.where(mobile: old_doc[:old_mobile]).first
      #   if u.present?
      #     # u.update!(mobile: @t[:owner][:mobile])
      #     MerchantUserBinding.where(merchant_id: m.id, user_id: u.id).destroy # 要删除旧的，再执行新的绑定
      #   end
      #   m.update! @t.to_mg_dot # 这里要先更新一次，否则无法正确调用add_manager方法
      #   m.reload
      #   m.add_manager
      # else # 如果不需要更新管理员手机号，直接更新信息就可以了
      #   m.update! @t.to_mg_dot
      # end
      m.update! @t.to_mg_dot

      # 如果是普通商户，修改信息后，自动变成入驻申请
      if m.comm_merchant? && !(curr_user.pooul?) && m.status.in?([1, 3])
        m.update!(status: 1)
        m.disable

        audit = { status: 1, audit_note: '客户更新商户', user_id: curr_uid }
        m.audit_logs.create! audit, AuditLog::Merchant
      end
      halt_ok
    end

    # 批量修改
    post '/batch_edit' do
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      data = @t.slice(:role_id, :business)
      data[:business].slice!(:service_call, :area_code, :province, :urbn, :area) if data[:business].present?
      data = data + @t.slice(:business_type, :arrears) if curr_user.pooul?
      items = Item.where(merchant_id: (m.platform_merchant? ? m.id : m[:platform_merchant_id])).pluck(:en_name).map(&:to_sym)
      data = data + @t.slice(*items) if items.present?
      m.descendants.in(_id: @t[:merchant_ids]).update_all(data.to_mg_dot) if @t[:merchant_ids].present? && data.present?
      halt_ok
    end

    # 根据传入的平台商户id，批量修改business_type，仅限普尔用户
    post '/batch_edit_business_type' do
      pooul_user_only!
      pm = PlatformMerchant.find(@t[:merchant_id])
      pm.descendants.update_all(business_type: @t[:business_type])
      halt_ok
    end

    # 修改或是上传用户的公钥
    put '/:mid/public_key' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/k'
      Merchant.find(mid).update! @t.slice(:public_key)
      halt_ok
    end

    # 修改或是上传用户的公钥和私钥对
    put '/:mid/keys' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/k'
      Merchant.find(mid).update! @t.slice(:public_key, :private_key)
      halt_ok
    end

    # 获取商户私钥
    get '/:mid/private_key' do |mid|
      halt_err :only_pos_user unless curr_user.pos_user?
      privs_required! mid, 'Merchant/k'

      halt_ok data: Merchant.find(mid).get_private_key
    end

    # 获取商户公钥
    get '/:mid/public_key' do |mid|
      check_is_internal(mid)
      m = Merchant.find(mid)
      halt_ok data: m[:public_key]
    end

    EXPORT_COMM_MERCHANTS = {
      parent_short_name: '父级商户简称',
      mrch_id:           '建行商户号',
      full_name:         '商户名称',
      bank_full_name:    '开户行',
      bank_sub_code:     '联行号',
      owner_name:        '银行户名',
      account_num:       '银行账号',
      merchant_id:       '普尔商户号',
      ccb_rate:          '建行费率',
      pos_id:            '建行终端代码'
    }
    get '/export_comm_merchants' do
      pooul_user_only!

      merchants = CommMerchant.where(params.slice(:_id, :parent_id, :status))
      csv_fn = "export_csvs/comm_merchants_#{ nonce_str }.csv"
      fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
      CSV.create_with_bom(fn_d, headers: EXPORT_COMM_MERCHANTS.values) do |csv|
        merchants.each do |m|
          bc = m.bank_cards.desc(:priority).first
          csv << [
            (m.parent.business[:short_name] rescue ''),
            ('`' + (m.ccb_info[:resp][:TX_INFO][:Mrch_ID] rescue '')),
            (m.corporate[:full_name] rescue ''),
            bc.try(:bank_full_name),
            ('`' + bc.try(:bank_sub_code).to_s),
            bc.try(:owner_name),
            ('`' + bc.try(:account_num).to_s),
            '`' + m._id,
            (m.ccb_info[:wx_rate] rescue ''),
            ('`' + (m.ccb_info[:resp][:TX_INFO][:POS_LIST][:Tmnl_Cd] rescue '')),
          ]
        end
      end
      dt = DownloadToken.create! file_name: csv_fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    EXPORT_TENANT_MERCHANTS = {
      license_type:                  '商户类型',
      merchant_id:                   '商户编号',
      partner_mch_id:                '自定义编号',
      business_short_name:           '商户简称',
      owner_name:                    '真实姓名',
      owner_idcard_num:              '身份证号',
      corporate_full_name:           '商户全称',
      parent_merchant_id:            '父级商户编号',
      parent_merchant_short_name:    '父级商户简称',
      cmbc_info_acc:                 '虚账号',
      cmbc_info_name:                '虚账号户名',
      business_province:             '省',
      business_urbn:                 '市',
      business_area:                 '区',
      business_address:              '详细地址',
    }
    post '/export_tenant_merchants' do
      privs_required! params[:merchant_id], 'Merchant/r'
      m = Merchant.find(params[:merchant_id])

      merchants = TenantMerchant.in(id: (@t[:merchant_ids] & m.descendant_ids))
      fn = "exports/tenant_merchants_#{ nonce_str }.xlsx"
      fn_d = PooulDailyBillSummary::ZIP_DIR + fn
      Axlsx::Package.new do |p|
        workbook = p.workbook
        workbook.add_worksheet(:name => "商户") do |sheet|
          title = workbook.styles.add_style({ b: true, sz: 12 })
          title_data = EXPORT_TENANT_MERCHANTS.values
          # 20190619 add 需要导出的自定义字段
          items = Item::Merchant.where(merchant_id: (m.platform_merchant? ? m.id : m[:platform_merchant_id]), need_export: true).desc(:sort).all
          title_data = title_data + items.map(&:cn_name) if items.count > 0
          # 20190605 add 需要实名付款的加一列，是否已配置付款人并且实名
          title_data = title_data + ['配置付款人', '已实名'] if merchants.first.platform_merchant.merchant_config[:need_identify]
          # 20201019 add 添加导出title前要将商户字眼全部换掉
          if m.platform_merchant? || m.tenant_merchant?
            pm = m.platform_merchant? ? m : m.platform_merchant
            it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
            title_data.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it.present? && it[:merchant_alias_name].present?
          end
          sheet.add_row title_data, style: title
          # 上面是title部分，下面是数据部分
          styles = []
          types = []
          num_style = workbook.styles.add_style({ format_code: '0.00' })
          EXPORT_TENANT_MERCHANTS.keys.each do |k|
            styles << (k =~ /_fee$/i ? num_style : nil)
            types << (k =~ /_fee$/i ? :float : :string)
          end
          merchants.each do |m|
            data = [
              Merchant::LICENSE_TYPE[m.license_type],
              m.id,
              m.try(:partner_mch_id),
              m.business[:short_name],
              m.dig(:owner, :name),
              m.dig(:owner, :idcard_num),
              (m.license_type == 3 ? nil : m.corporate[:full_name]),
              m.parent.id,
              m.parent.business[:short_name],
              m.get_fund_acc,
              m.get_fund_acc_name,
              m.dig(:business, :province),
              m.dig(:business, :urbn),
              m.dig(:business, :area),
              m.dig(:business, :address),
            ]
            # 20190619 add 需要导出的自定义字段
            items.map(&:en_name).each { |en_name| data << m.try(en_name.to_sym) } if items.count > 0
            # 20190605 add 需要实名付款的加一列，是否已配置付款人并且实名
            if m.platform_merchant.merchant_config[:need_identify]
              data << (m.merchant_config.allow_users.length > 0 ? '是' : '')
              data << (m.merchant_config.allow_users.select{ |au| au[:user_ids]&.length.to_i > 0 }.length > 0 ? '是' : '')
            end
            sheet.add_row data, types: types, style: styles
          end
        end
        p.serialize(fn_d)
      end
      dt = DownloadToken.create! file_name: fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 导出全部入驻
    post '/export_all_tenants' do
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])

      ExportJob.make_job(export_type: 'all_tenants', merchant_id: m.id, user_id: curr_uid, cond: @t.to_hash_doc)
      halt_ok
    end

    # 导出入驻和用户
    post '/export_tenant_users' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      # privs_required! params[:merchant_id], 'Merchant/r'
      pm = Merchant.find(params[:merchant_id])
      halt_err :not_platform unless pm.platform_merchant?

      ExportJob.make_job(export_type: 'tenant_users', merchant_id: pm.id, user_id: curr_uid)
      halt_ok
    end

    # 批量为普通商户创建路由和费率
    post '/import_comm_route_fee' do
      pooul_user_only!

      errs = []
      idx = 0
      CSV.foreach(@t[:csv_file][:tempfile]) do |row|
        if idx == 0
          idx += 1
          next
        end
        begin
          CommMerchant.find(row[7].sub('`', ''))
        rescue
          errs << "第#{ idx }行找不到商户"
          idx += 1
          next
        end
        route = {
          pay_type: ['wechat.scan', 'wechat.micro', 'wechat.jsurl', 'wechat.jsminipg', 'wechat.jsapi'],
          channel_mch_id: row[1].sub('`', ''),
          channel_key: row[10],
          ccb_pos_id: row[9].sub('`', ''),
          merchant_id: row[7].sub('`', ''),
        }
        begin
          PayRoute::Ccb.create!(route)
        rescue
          errs << "第#{ idx }行创建路由失败"
          idx += 1
          next
        end
        fee_rate = {
          pay_type: ['wechat.scan', 'wechat.micro', 'wechat.jsurl', 'wechat.jsminipg', 'wechat.jsapi'],
          settle_rate: row[8],
          merchant_id: row[7].sub('`', ''),
        }
        begin
          MerchantFeeRate.create!(fee_rate)
        rescue
          errs << "第#{ idx }行创建费率失败"
          idx += 1
          next
        end
        idx += 1
        if idx > 200
          errs << '不能超过200行数据，第200行往下不再创建，请再次提交'
          break
        end
      end
      errs.empty? ? halt_ok : halt_err(msg: errs)
    end

    # 批量为入驻商户导入限制付款人
    post '/import_allow_users' do
      pooul_user_only!

      errs = []
      data = {}
      idx = 0
      pm = PlatformMerchant.find(params[:merchant_id])
      CSV.foreach(@t[:csv_file][:tempfile], encoding: "GBK:UTF-8") do |row|
        if idx == 0
          idx += 1
          next
        end
        begin
          TenantMerchant.find_by(platform_merchant_id: params[:merchant_id], _id: row[0].sub('`', ''))
        rescue
          errs << "第#{ idx }行找不到商户"
          idx += 1
          next
        end
        data[row[0]] = data[row[0]].to_a << { real_name: row[1], idcard_num: row[2], mobile: row[3] }
        idx += 1
        if idx > 1000
          errs << '不能超过1000行数据'
          break
        end
      end
      if errs.empty?
        data.each do |mid, allow_users|
          # MerchantConfig.find_by(merchant_id: mid).update(allow_users: allow_users)
          # 20201217 add 改成auth_users的方式了
          allow_users.each { |au| AuthUser.create!(au + { merchant_id: mid }) }
        end
        halt_ok
      else
        halt_err(msg: errs)
      end
    end

    # 获取所有父级，到平台位置
    get '/internal_parents' do
      pooul_user_only!
      halt_ok data: Merchant.find(params[:merchant_id]).internal_parents
    end

    # 获取这个平台下，所有商户
    get '/internal_merchants' do
      pooul_user_only!
      m = Merchant.find(params[:merchant_id])
      halt_ok data: Merchant.in(_id: m.internal_ids).can_use
    end

    # 更新某个平台商户的业务层级是否有下级
    get '/update_platform_desc_business' do
      pooul_user_only!
      pm = PlatformMerchant.find(params[:platform_merchant_id])
      all_business = pm.descendants.where(business_type: true).all
      all_tenant = pm.descendants.where(business_type: false).all
      all_business.each do |m|
        if all_business.select{ |b| b.level_code.length > m.level_code.length && b.level_code[0...m.level_code.length] == m.level_code }.first.present?
          m.update!(desc_business: true)
        else
          m.update!(desc_business: false)
        end
        if all_tenant.select{ |b| b.level_code.length > m.level_code.length && b.level_code[0...m.level_code.length] == m.level_code }.first.present?
          m.update!(desc_tenant: true)
        else
          m.update!(desc_tenant: false)
        end
      end
      halt_ok
    end

    # 查询当前或某商户旗下下一级商户信息
    post '/next_tenants' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      merchants = m.next_level.where(@t || {})
      halt_ok data: params[:page_size] ? page(merchants) : merchants
    end

    # 前端展示业务层级关系时不好处理，使用接口展示
    get '/business_relation' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      data = [m]
      parent_m = m
      while parent_m.id != curr_mid
        parent_m = parent_m.parent
        data << parent_m
      end
      halt_ok data: data.reverse.map{ |m| m.dig(:business, :short_name) }
    end

    # 查询某个商户旗下所有的商户id
    get '/desc_ids' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = poc_merchant
      halt_ok data: m.descendant_ids
    end

    # 查询某个业务级旗下的经销商数量
    get '/business_desc_count' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      d = m.descendants.where(business_type: false)
      d = d.where(status: params[:status]) if params[:status].present?
      halt_ok data: d.count
    end

    # 查询当前商户下的业务级数量
    get '/business_count' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      d = m.descendants.where(business_type: true)
      d = d.where(status: params[:status]) if params[:status].present?
      halt_ok data: d.count
    end

    # 查询当前商户下的会员数量
    get '/business_desc_5_count' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      d = m.descendants.where(business_type: 5)
      d = d.where(status: params[:status]) if params[:status].present?
      halt_ok data: d.count
    end

    # 查询当前商户下的数量
    get '/desc_count' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      d = m.descendants
      d = d.where(status: params[:status]) if params[:status].present?
      halt_ok data: d.count
    end

    # 查询商户信息
    get '/:mid' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      # privs_required! mid, 'Merchant/r'
      m = Merchant.find(mid)
      m.merge!(role_info: Role.where(_id: m[:role_id]).first) if m[:role_id].present?
      m.merge!(platform_merchant_info: m.platform_merchant.basic_info) if m[:platform_merchant_id].present?
      m.merge!(role_template_info: RoleTemplate.where(_id: m[:role_template_id]).first) if m[:role_template_id].present?
      mc = MerchantConfig.where(merchant_id: m.id).first
      m.merge!(preset_fee: mc[:preset_fee]) if mc.present?
      halt_ok data: m
    end

    # 管家婆使用，通过自定义编号查询
    post '/search_by_partner_mch_id' do
      halt_ok data: poc_merchant.descendants.where(partner_mch_id: @t[:partner_mch_id])
    end

    # 正则搜索
    post '/regex_search' do
      privs_required! curr_mid, 'Merchant/s'

      _types = @t.delete(:_types) if @t && @t[:_types]
      parent_id = @t.delete(:parent_id) if @t && @t[:parent_id]
      regex = @t.delete(:regex)
      need_curr = @t.delete(:need_curr)
      next_level_count = @t.delete(:next_level_count).to_i if @t && @t[:next_level_count] # 不能通知传parent_id和need_curr

      if need_curr
        data = poc_merchant.descendants_and_self
      elsif next_level_count
        data = poc_merchant.where(level_code: poc_merchant.next_regexp(next_level_count))
      else
        data = poc_merchant.descendants
      end

      data = data.can_use.where(@t)
      data = data.in(_type: _types) if _types
      data = data.where(parent_id: parent_id) if parent_id
      data = data.or(
            { 'business.short_name' => /#{ regex }/ },
            { 'owner.name' => /#{ regex }/ },
            { partner_mch_id: /#{ regex }/ },
            { _id: /#{ regex }/ }
           )
        .limit(100).desc(:created_at).map { |m|
          m.basic_info.merge({
            platform_merchant_id: m[:platform_merchant_id],
            parent_id: m[:parent_id],
            role_id: m[:role_id],
            _type: m._type,
            level_code: m.level_code,
            status: m.status,
            business_type: m[:business_type],
            desc_business: m[:desc_business],
            desc_tenant: m[:desc_tenant],
          })
        }

      halt_ok data: data
    end

    # p后台根据_ids批量绑定pos机或云音箱需要提前查询
    post '/p_check_info' do
      pooul_user_only!

      merchants = Merchant.in(_id: @t[:_ids]).all
      mubs = MerchantUserBinding.where(:merchant_id.in => @t[:_ids], user_id: @t[:user_id]).all

      halt_ok data: @t[:_ids].map { |id|
        m = merchants.to_a.select{ |m| m.id == id }.first
        if m.present?
          mub = mubs.to_a.select{ |mub| mub.merchant_id == id }.first
          mub.present? ? m.merge({ msg: '已绑定' }) : m.merge({ msg: '正常' })
        else
          { _id: id, msg: '商户id无效' }
        end
      }
    end

    # p后台有需要批量查商户信息的，传入_ids
    post '/p_search' do
      pooul_user_only!

      qable = poc_merchant.descendants

      qable = qable.in(_type: @t.delete(:_types)) if @t && @t[:_types]
      qable = qable.in(_id: @t.delete(:_ids)) if @t && @t[:_ids]

      halt_ok data: qable.where(@t || {}).desc(:created_at)
    end

    # p后台出一个类型search_page的功能
    post '/p_search_page' do
      pooul_user_only!

      nolimit = @t.extract!(:nolimit).to_h[:nolimit]

      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]
      _types = @t.delete(:_types) if @t && @t[:_types]
      zt_info_merid = @t.delete(:zt_info_merid) if @t && @t[:zt_info_merid]

      qable = poc_merchant.descendants.includes(:parent).where(@t)

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at
      qable = qable.in(_type: _types) if _types
      qable = qable.where('zt_info.merid' => zt_info_merid) if zt_info_merid
      # 分页
      if nolimit
        data = page_by_custom2(qable)
      else
        data = page_by_custom(qable)
      end
      # 拿平台商户信息
      pms = PlatformMerchant.in(id: data.pluck(:platform_merchant_id)).map{ |pm| [pm.id, pm.dig(:business, :short_name)] }.to_h

      halt_ok data: data.map{ |m| m.as_json.merge(
        created_at: m.created_at.to_f,
        updated_at: m.updated_at.to_f,
        balance: m.balance,
        platform_merchant_short_name: pms[m[:platform_merchant_id]],
      ) }
    end

    # p后台导出
    post '/p_search_page_export' do
      pooul_user_only!

      export_type = @t.delete(:export_type)
      ExportJob.make_job(export_type: export_type, merchant_id: curr_mid, user_id: curr_uid, cond: @t.to_hash_doc.merge(merchant_id: params[:merchant_id]))
      halt_ok
    end

    # 普通搜索
    post '/search' do
      privs_required! curr_mid, 'Merchant/s'
      halt_ok data: page_by_created_at(poc_merchant.descendants.can_use.where(@t))
    end

    # 搜索分页
    post '/search_page' do
      privs_required! curr_mid, 'Merchant/s'

      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]
      _types = @t.delete(:_types) if @t && @t[:_types]

      qable = poc_merchant.descendants.includes(:parent).can_use.where(@t)

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at
      qable = qable.in(_type: _types) if _types

      halt_ok data: page_by_created_at(qable).map{ |m| m.as_json.merge(
        created_at: m.created_at.to_f,
        updated_at: m.updated_at.to_f,
        balance: m.balance
      ) }
    end

    # 依据sort排序分页
    post '/search_page_by_sort' do
      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]
      _types = @t.delete(:_types) if @t && @t[:_types]

      qable = poc_merchant.descendants.includes(:parent).can_use.where(@t)

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at
      qable = qable.in(_type: _types) if _types

      data = page_by_sort(qable)
      auth_users = AuthUser.in(merchant_id: data.pluck(:_id)).all
      mcs = MerchantConfig.in(merchant_id: data.pluck(:_id)).all

      halt_ok data: data.map{ |m| m.as_json.merge(
        created_at: m.created_at.to_f,
        updated_at: m.updated_at.to_f,
        balance: m.balance,
        auth_users_count: auth_users.select{ |au| au.merchant_id == m.id }.count,
        preset_fee: mcs.select{ |mc| mc.merchant_id == m.id }.first[:preset_fee],
      ) }
    end

    # 依据查询传入类似参数，得到总数量
    post '/search_summary' do
      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]
      _types = @t.delete(:_types) if @t && @t[:_types]

      qable = poc_merchant.descendants.can_use.where(@t)

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at
      qable = qable.in(_type: _types) if _types

      halt_ok data: qable.count
    end

    # 查询往下一级所有的商户
    post '/sub_list' do
      privs_required! curr_mid, 'Merchant/s'

      # merchants = poc_merchant.next_level.can_use.where(@t).includes(:merchant_config).desc(:created_at)
      merchants = page_by_created_at(poc_merchant.next_level.can_use.where(@t).includes(:merchant_config))

      dt_rng = (Time.current - 1.month).to_date.all_month
      auth_users = AuthUser.in(merchant_id: merchants.pluck(:_id)).all

      data = []
      merchants.each do |m|
        s = m.sub_basic_info
        s[:merchant_config_info] = m.merchant_config.tenant_info
        s[:sub_count] = m.next_level.can_use.count
        r = Role.find(m[:role_id])
        s[:role_name] = r.name
        s[:role_privs] = r.get_privs
        # mids = m.merchant_config.desc == 1 ? m.descendant_ids : [m._id]
        # mids = []
        # mids << m._id if s[:role_privs].include?(121)
        # mids << m.descendant_ids if s[:role_privs].include?(122)
        s[:auth_users_count] = auth_users.select{ |au| au.merchant_id == m.id }.count
        mids = (s[:role_privs].include?(121) && s[:role_privs].include?(122)) ? (m.descendant_ids << m.id) : (s[:role_privs].include?(122) ? m.descendant_ids : [m.id])
        last_total = PooulDailyBillSummary.where(:merchant_id.in => mids, w_date: dt_rng).sum('summary.total.total_fee')
        s[:summary] = { last_month: last_total }
        # s[:balance_summary] = BalanceAccount.where(:merchant_id.in => m.next_level.map(&:id)).sum(:balance)
        s[:balance] = BalanceAccount.where(merchant_id: m.id).first.try(:balance).to_i
        data << s
      end

      halt_ok data: data
    end

    # 查询下一级所有商户的余额汇总
    post '/sub_balance_summary' do
      mids = poc_merchant.next_level.can_use.where(@t).pluck(:_id)
      halt_ok data: { balance_summary: BalanceAccount.where(:merchant_id.in => mids).sum(:balance) }
    end

    # 查询下级所有商户类型总数
    get '/:merchant_id/summary' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! curr_mid, 'Merchant/s'

      m = Merchant.find(mid)
      partner_count = m.descendants.where(_type: 'Ns::PartnerMerchant').can_use.count
      comm_count = m.descendants.where(_type: 'Ns::CommMerchant').can_use.count
      platform_count = m.descendants.where(_type: 'Ns::PlatformMerchant').can_use.count
      tenant_count = m.descendants.where(_type: 'Ns::TenantMerchant').can_use.count
      all_count = partner_count + comm_count + platform_count + tenant_count

      halt_ok data: [partner_count, comm_count, platform_count, tenant_count, all_count]
    end

    #审核商户状态
    post '/:merchant_id/audit' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      # pooul_user_only!
      d = Merchant.find(mid)
      # 20200826 add 如果有未结清账单，则报错
      halt_err :credit_order_not_complete if @t[:status].to_i == 4 && CreditOrder.where(merchant_id: d.id, status: -1).exists?
      d.update! @t.slice(:status)
      @t[:status].to_i == 5 && d.enable || d.disable

      d.delete_bindeds if @t[:status] == 4
      d.audit_logs.create! @t.slice(:status, :audit_note).merge(user_id: curr_uid), AuditLog::Merchant

      # 20220412 add 审核通过时，如果满足子账号条件，却未生成子账号的，生成一次
      if @t[:status].to_i == 5
        # 订单收银台子账号
        if d.ddsyt_setup_account_condition? && d[:ddsyt_info].blank?
          DdsytUtils.open_acc(d)
          if (t = d.platform_merchant.dig(:ddsyt_config, :ecp_bank_branch)).present?
            d.update 'ddsyt_info.ecp_bank_branch' => t
            d.reload #note: 否则数据不会刷新。as_json也不会。
          end
        end
        # 自动开通民生帐户
        if d.cmbc_setup_account_condition? && d[:cmbc_info].blank?
          CmbcUtils.test001(d)
          if (t = d.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
            d.update 'cmbc_info.ecp_bank_branch' => t
            d.reload #note: 否则数据不会刷新。as_json也不会。
          end
        end
      end

      # 20200303 add 中投进件支付和提现路由相关
      if @t[:status].to_i == 5 && d.tenant_merchant? && d.platform_merchant.merchant_config.try(:zt_sign) && curr_user.pooul?
        if @t[:withdraw_route]
          halt_err :sign_three_incomplete unless d.dig(:zt_info, :zt_sign_three) # 如果没有完成签约报错
          # 自动创建提现路由
          WithdrawRoute.create!(@t[:withdraw_route].slice(:is_percent, :withdraw_fee) + {
            withdraw_type: 3,
            merchant_id: d.id,
            sp_mch_id: PayRoute::Ztfz::PLATMERID,
            sub_mch_id: d.dig(:zt_info, :merid),
          })
          # 检查是否有余额，没有要创建
          ba = BalanceAccount.where(account_type: 3, merchant_id: d.id).first
          if ba.blank?
            BalanceAccount.create!(
              account_type: 3,
              merchant_id: d.id,
              allow_withdraw: true,
              auto_withdraw: false,
              withdraw_limit: 0,
            )
          end
        end
        if @t[:pay_route]
          halt_err :sign_three_incomplete unless d.dig(:zt_info, :zt_sign_three) # 如果没有完成签约报错
          halt_err :barcodepay_incomplate unless d.dig(:zt_info, :WEIXIN).present? || d.dig(:zt_info, :ALI).present?
          # 自动创建支付路由
          pay_type = []
          pay_type.concat(['wechat.scan', 'wechat.micro', 'wechat.jsapi', 'wechat.jsminipg']) if d.dig(:zt_info, :WEIXIN).present?
          pay_type.concat(['alipay.scan', 'alipay.micro', 'alipay.jsapi']) if d.dig(:zt_info, :ALI).present?
          mc = (d.tenant_merchant? ? d.platform_merchant : d).merchant_config
          PayRoute::Ztfzout.create!(@t[:pay_route].slice(:settle_rate) + {
            merchant_id: d.id,
            channel_mch_id: d.dig(:zt_info, :merid),
            pay_type: pay_type,
            settle_method: 2,
            zt_platmerid: mc[:zt_platmerid],
            zt_platpwd: mc[:zt_platpwd],
            zt_platpfx: mc[:zt_platpfx],
            zt_platpfx_id: mc[:merchant_id],
            zt_bill_user: mc[:zt_bill_user],
            zt_bill_pwd: mc[:zt_bill_pwd],
            is_out_fee: mc[:zt_is_out],
            prifit_merid: mc[:zt_prifit_merid],
          })
        end
        if d.dig(:zt_info, :notify_url).present?
          d.reload
          udoc = d.as_json
          t = {
            url:             d.dig(:zt_info, :notify_url),
            jwt_str:         udoc.to_pooul_jwt,
            merchant_id:     d.id,
            jwt_content:     udoc
          }
          k = 'zt_sign_audit_cb'
          NotifyJob.Constget(k).push!(t)
        end
      end

      halt_ok data: d
    end

    #批量审核商户状态
    post '/batch_audit' do
      halt_err :not_platform unless curr_user.pooul? || curr_merchant.platform_merchant?
      # pooul_user_only!
      # 20200826 add 如果有未结清账单，则报错
      halt_err :credit_order_not_complete if @t[:status].to_i == 4 && CreditOrder.where(:merchant_id.in => @t[:merchant_ids], status: -1).exists?
      Merchant.in(_id: @t[:merchant_ids]).each do |m|
        m.update!(status: @t[:status])
        @t[:status].to_i == 5 && m.enable || m.disable

        m.delete_bindeds if @t[:status] == 4
        audit = @t.slice(:status, :audit_note).merge({ user_id: curr_uid })
        m.audit_logs.create! audit, AuditLog::Merchant
      end

      halt_ok
    end

    get '/:merchant_id/audit' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      # pooul_user_only!
      privs_required! mid, 'Merchant/r'

      if params[:type] == 'merchant'
        halt_ok data: AuditLog::Merchant.where(merchant_id: mid)
      elsif params[:type] == 'auth_user'
        halt_ok data: AuditLog::AuthUser.where(merchant_id: mid)
      else
        halt_ok data: Merchant.find(mid).audit_logs
      end
    end

    # 创建一个，该商户的绑定码
    post '/:merchant_id/binding_code' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'BindingCode/c'
      d = BindingCode.create! @t.merge(merchant_id: mid, invitor_id: curr_uid)
      halt_ok data: d.id.to_s
    end

    get '/:merchant_id/binding_code' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'BindingCode/r'
      halt_ok data: BindingCode.where(merchant_id: mid)
    end

    # 用户设置当前默认的merchant
    put '/:merchant_id/current' do |mid|
      halt_err :not_binded_merchant unless curr_user.binded_merchant_ids.include?(mid)
      curr_user.update! curr_merchant_id: mid
      halt_ok
    end

    # 导入模板
    post '/import_template' do
      pm = curr_merchant.platform_merchant? ? curr_merchant : curr_merchant.platform_merchant
      mc = MerchantConfig.where(merchant_id: pm.id).first
      it = IndustryTemplate.where(_id: pm[:industry_template_id]).first
      if @t[:import_type].to_i == 1
        headers = ['用户名','密码','父级商户编号','商户简称','营业类型','自定义商户编号','姓名','身份证号','公司名称','营业执照编号','手机号码','开通子账簿(yes/YES为开通，no/NO为不开通)','手机号注册用户','角色编号','是否业务级(是填“true”，否填“false”)', '省', '市', '区', '详细地址']
      elsif mc.login_username
        headers = ['父级商户编号','自定义商户编号','营业类型','商户简称','公司名称','营业执照编号','姓名','身份证号','管理员用户名','密码','开通子账簿(yes/YES为开通，no/NO为不开通)','是否业务级(是填“true”，否填“false”)', '省', '市', '区', '详细地址']
      else
        headers = ['父级商户编号','自定义商户编号','营业类型','商户简称','公司名称','营业执照编号','姓名','身份证号','管理员手机号码','密码','开通子账簿(yes/YES为开通，no/NO为不开通)','是否业务级(是填“true”，否填“false”)', '省', '市', '区', '详细地址']
      end
      headers.map! { |h| h.gsub('商户', it[:merchant_alias_name]) } if it[:merchant_alias_name].present?
      if @t[:xlsx].present?
        csv_fn = "export_csvs/import_merchants_tpl_#{ nonce_str }.xlsx"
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
        csv_fn = "export_csvs/import_merchants_tpl_#{ nonce_str }.csv"
        fn_d = PooulDailyBillSummary::ZIP_DIR + csv_fn
        CSV.create_with_bom(fn_d) { |csv| csv << headers }
      end
      dt = DownloadToken.create! file_name: csv_fn
      halt_ok data: MyEnv.https_prefix + '/downloads/download_by_date?download_token=%s' % dt.id.to_s
    end

    # 批量导入商户，新
    post '/import_new' do
      # 限定平台商户
      m = poc_merchant
      halt_err :not_correct_priv unless m.platform_merchant? || m[:business_type] == true

      parent_ids = m.descendant_ids << m.id
      if @t[:xlsx].present?
        err, res = Import.check_merchant_xlsx_new(@t[:csv_file][:tempfile], @t[:import_type], parent_ids)
      else
        err, res = Import.check_merchant_csv_new(@t[:csv_file][:tempfile], @t[:import_type], parent_ids)
      end
      if err.empty?
        import = Import.create!({ subject: 'merchant', merchant_id: m.id, total: res.length } + @t.slice(:import_type, :role_id))
        res.each_with_index do |r, i|
          ts = Time.current.to_i + ((i / 40) * 60) # 一分钟塞40条进去
          import.merchant_imports << Job::MerchantImport.make_job(row_index: (i + 1), row: r, created_at: ts, updated_at: ts)
        end
        halt_ok
      else
        halt_err msg: err
      end
    end

    # # 批量导入商户
    post '/import' do
      # 限定平台商户
      m = poc_merchant
      halt_err :not_correct_priv unless m.platform_merchant? || m[:business_type] == true
      # 权限检查
      # privs_required! curr_mid, 'Merchant/c', :desc_privs
      # privs_required! curr_mid, 'BindingCode/c', :desc_privs

      parent_ids = m.descendant_ids << m.id
      if @t[:xlsx].present?
        err, res = Import.check_merchant_xlsx(@t[:csv_file][:tempfile], parent_ids)
      else
        err, res = Import.check_merchant_csv(@t[:csv_file][:tempfile], parent_ids)
      end
      if err.empty?
        import = Import.create!(subject: 'merchant', merchant_id: m.id, total: res.length)
        res.each_with_index do |r, i|
          ts = Time.current.to_i + ((i / 40) * 60) # 一分钟塞40条进去
          import.merchant_imports << Job::MerchantImport.make_job(row_index: (i + 1), row: r, created_at: ts, updated_at: ts)
        end
        halt_ok
      else
        halt_err msg: err
      end
    end

    # # 批量导入商户，货拉拉用
    # post '/import_for_hll' do
    #   # 限定平台商户
    #   m = poc_merchant
    #   halt_err :not_platform unless m.platform_merchant?

    #   err, res = Import.check_hll_merchant_csv(@t[:csv_file][:tempfile], m)
    #   if err.empty?
    #     import = Import.create!(subject: 'merchant', merchant_id: m.id, total: res.length)
    #     res.each_with_index do |r, i|
    #       ts = Time.current.to_i + ((i / 40) * 60) # 一分钟塞40条进去
    #       import.hll_merchant_imports << Job::HllMerchantImport.make_job(row_index: (i + 1), row: r, created_at: ts, updated_at: ts)
    #     end
    #     halt_ok
    #   else
    #     halt_err msg: err
    #   end
    # end

    # 修改父级商户
    put '/:merchant_id/parent' do |mid|
      if curr_merchant.pooul_merchant?
        pm = Merchant.find(params[:platform_merchant_id])
      else
        halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant[:business_type] == true
        pm = curr_merchant.tenant_merchant? ? curr_merchant.platform_merchant : curr_merchant
      end
      halt_err :config_err unless pm.merchant_config.try(:allow_update_parent)
      # privs_required! mid, 'Merchant/u'

      if curr_merchant.pooul_merchant?
        mids = pm.descendant_ids << curr_mid
      else
        mids = curr_merchant.descendant_ids << curr_mid
      end

      # m = Merchant.find(mid)
      m = curr_merchant.descendants.find(mid)
      halt_err :not_tenant unless m.tenant_merchant?
      halt_err :parent_id_err if @t[:parent_id].in?(m.descendant_ids << m.id) || @t[:parent_id] == m.parent_id
      halt_err :parent_id_err if !@t[:parent_id].in?(mids)
      # halt_err :user_restricted unless curr_merchant.platform_merchant? || curr_user.pooul?

      # m.change_parent(@t[:parent_id])
      cp_log = ChangeParentLog.create!(body: [{ mid: m.id, old_parent_id: m.parent_id, parent_id: @t[:parent_id] }], user_id: curr_uid)
      pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" id=' + cp_log.id.to_s + ' ruby change_parent_log.rb')
      Process.detach(pid)
      halt_ok data: cp_log.id
    end

    # 查询更改父级进度
    post '/query_change_process' do
      cp_log = ChangeParentLog.find(params[:id])
      halt_ok data: cp_log.slice(:status, :err, :fail_idx, :debug)
    end

    # 批量更换父级商户
    post '/batch_parent' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      if curr_merchant.pooul_merchant?
        pm = Merchant.find(params[:platform_merchant_id])
      else
        halt_err :not_correct_priv unless curr_merchant.platform_merchant? || curr_merchant[:business_type] == true
        pm = curr_merchant.tenant_merchant? ? curr_merchant.platform_merchant : curr_merchant
      end
      halt_err :config_err unless pm.merchant_config.try(:allow_update_parent)
      # privs_required! pm, 'Merchant/u'

      if curr_merchant.pooul_merchant?
        mids = pm.descendant_ids << curr_mid
      else
        mids = curr_merchant.descendant_ids << curr_mid
      end

      res = []
      err = []
      idx = 0
      workbook = Roo::Spreadsheet.open(@t[:csv_file][:tempfile].path)
      worksheets = workbook.sheets
      worksheets.each do |worksheet|
        workbook.sheet(worksheet).each do |r|
          row = r.map { |cell| cell.class.to_s == 'Float' ? cell.to_i.to_s : cell.to_s }

          ((idx += 1) && next) if idx == 0
          if row.length != 3
            err = ['导入数据格式错误']
            break
          end
          if idx > 200
            err = ['导入数据太大，不能超过200条']
            break
          end
          if (row - mids).present? # 如果有不存在当前商户旗下的商户id或者父级id，则报错
            err << "第#{idx}行商户id或父级id不存在"
            idx += 1
            next
          end
          # 太耗时，移动至异步环节
          # m = curr_merchant.descendants.find(row[0])
          # err << "第#{idx}行商户不是入驻商户" unless m.tenant_merchant?
          # err << "第#{idx}行旧父级id填写错误" if row[1] != m[:parent_id]
          # err << "第#{idx}行新父级id填写错误" if row[2].in?(m.descendant_ids << m.id) || row[1] == row[2]

          res << row if err.empty?
          idx += 1
        end
      end

      if err.empty?
        body = []
        res.each_with_index do |row, idx|
          # m = pm.descendants.find(row[0])
          # m.change_parent(row[2])
          body << { mid: row[0], old_parent_id: row[1], parent_id: row[2] }
        end
        cp_log = ChangeParentLog.create!(body: body, user_id: curr_uid)
        pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" id=' + cp_log.id.to_s + ' ruby change_parent_log.rb')
        Process.detach(pid)
        halt_ok data: cp_log.id
      else
        halt_err msg: err
      end
    end

    # 读取商户特殊配置
    get '/:merchant_id/config' do |mid|
      privs_required! mid, 'Merchant/r'

      halt_ok data: Merchant.find(mid).merchant_config
    end

    # 商户特殊配置
    put '/:merchant_id/config' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/u'
      m = Merchant.find(mid)
      mc = m.merchant_config
      mc = m.create_merchant_config.create(@t) unless mc
      @t.delete(:sms_count) # 不能随意更改配置中的短信数量
      mc.update @t

      if m.platform_merchant?
        m.update_descendants_merchant_config(@t)
      end

      halt_ok
    end

    # 批量重置所有下级入驻商户登陆密码
    post '/batch_reset_password' do
      pooul_user_only!
      m = Merchant.find(params[:merchant_id])
      halt_err :not_platform unless m.platform_merchant?
      user_ids = MerchantUserBinding.where(:merchant_id.in => m.descendant_ids).pluck(:user_id)
      User.where(:_id.in => user_ids.uniq).each do |u|
        u.update(password: @t[:password])
      end
      halt_ok
    end

    # # 批量更改某个平台商户下的所有入驻商户的配置
    # post '/config' do
    #   privs_required! params[:merchant_id], 'Merchant/u'
    #   m = Merchant.find(params[:merchant_id])
    #   halt_err :not_platform unless m.platform_merchant?

    #   m.update_descendants_merchant_config(@t)

    #   halt_ok
    # end

    # 普通中投商户认证
    post '/zt_supply_info' do
      pooul_user_only!
      m = Merchant.find(params[:merchant_id])
      route = PayRoute.find(@t[:route_id])
      bk = BankCard.find(@t[:bank_card_id])
      url = 'https://www.umbpay.com/qrpay/apitrans/service.do'
      head = {
        platmerid: route[:channel_mch_id],
        tranflow: route[:channel_mch_id] + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'QR1005',
        clienttime: Time.now.strftime('%Y%m%d%H%M%S')
      }
      body = {
        merid: route[:channel_mch_id],
        chltype: @t[:chltype], # ALI WEIXIN
        merchantname: m.dig(:corporate, :full_name),
        aliasname: m.dig(:business, :short_name),
        industryid: @t[:industryid],
        appid: @t[:appid],
        servtel: m.dig(:business, :service_call),
        contactname: m.dig(:owner, :name),
        contactid: m.dig(:owner, :idcard_num),
        contactphone: m.dig(:owner, :mobile),
        contactemail: m.dig(:owner, :email),
        contacttype: 'LEGAL_PERSON',
        address: m.dig(:corporate, :address),
        provincecode: m.dig(:corporate, :area_code)[0, 2].to_s + '0000',
        citycode: m.dig(:corporate, :area_code)[0, 4].to_s + '00',
        districtcode: m.dig(:corporate, :area_code),
        businessLicense: m.dig(:corporate, :license_num),
        businessLicenseType: 'NATIONAL_LEGAL_MERGE',
        cardNo: bk[:account_num],
        cardName: bk[:owner_name],
      }.compact_blank
      data = { message: { data: { body: body, head: head }, sign: route.sign(body) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: route.encrypt(data.to_json)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = route.decrypt(response.body)
      ret = JSON.parse(resp).deep_symbolize_keys
      result = {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
      }
      halt_ok result
    end

    # 中投分账商户认证
    post '/ztfz_supply_info' do
      pooul_user_only!
      m = Merchant.find(params[:merchant_id])
      route = PayRoute.find(@t[:route_id])
      bk = BankCard.find(@t[:bank_card_id])
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: 'CF2000733932',
        tranflow: 'CF2000733932' + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS018',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: route[:channel_mch_id],
        chlcode: m.zt_info[@t[:chltype]]['chlcode'], # Qr004
        chltype: @t[:chltype], # ALI WEIXIN
        merchantname: m.dig(:corporate, :full_name),
        aliasname: m.dig(:business, :short_name),
        industryid: @t[:industryid],
        appid: @t[:appid],
        servtel: m.dig(:business, :service_call),
        contactname: m.dig(:owner, :name),
        contactid: m.dig(:owner, :idcard_num),
        contactphone: m.dig(:owner, :mobile),
        contactemail: m.dig(:owner, :email),
        contacttype: 'LEGAL_PERSON',
        address: m.dig(:corporate, :address),
        provincecode: m.dig(:corporate, :area_code)[0, 2].to_s + '0000',
        citycode: m.dig(:corporate, :area_code)[0, 4].to_s + '00',
        districtcode: m.dig(:corporate, :area_code),
        businessLicense: m.dig(:corporate, :license_num),
        businessLicenseType: 'NATIONAL_LEGAL_MERGE',
        cardNo: bk[:account_num],
        cardName: bk[:owner_name],
      }.compact_blank
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ZtSignUtils.ztfz_sign(d, m) } }
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ZtSignUtils.ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ZtSignUtils.ztfz_decrypt(response.body, m)
      ret = JSON.parse(resp).deep_symbolize_keys
      result = {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg]
      }
      halt_ok result
    end

    # 直销银行配置
    put '/:merchant_id/cmbc_direct' do |mid|
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)
      privs_required! mid, 'Merchant/k'
      m = Merchant.find(mid)
      # # 处理 client_jks 文件
      # if @t[:clientJksPath]
      #   dest = DIRECT_CLIENT_JKS_FILE % m.id
      #   FileUtils.cp(@t[:clientJksPath][:tempfile], dest)
      #   @t[:clientJksPath] = true
      # end
      # # 处理 trust_jks 文件
      # if @t[:trustJksPath]
      #   dest = DIRECT_TRUST_JKS_FILE % m.id
      #   FileUtils.cp(@t[:trustJksPath][:tempfile], dest)
      #   @t[:trustJksPath] = true
      # end
      body = { merchant_id: mid }
      if @t[:clientJksPath]
        body[:client_jks] = @t[:clientJksPath][:tempfile]
        @t[:clientJksPath] = true
      end
      if @t[:trustJksPath]
        body[:trust_jks] = @t[:trustJksPath][:tempfile]
        @t[:trustJksPath] = true
      end
      if @t[:merchantPrivateKey]
        body[:sm2] = @t[:merchantPrivateKey]
      end
      HTTParty.post('https://md.pooul.com/java_tool/upload_jks', body: body, verify: false, headers: { 'content-Type' => 'multipart/form-data' })
      # 更新 merchant 资料
      m.partial_update cmbc_direct: @t
      # # 处理 sm2 文件
      # if @t[:merchantPrivateKey]
      #   fn = DIRECT_SM2_FILE % m.id
      #   File.write(fn, @t[:merchantPrivateKey])
      # end

      halt_ok
    end

    INSERT_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312" standalone="yes"?>
      <TX>
        <REQUEST_SN>%{request_sn}</REQUEST_SN>
        <CUST_ID>%{cust_id}</CUST_ID>
        <USER_ID>%{user_id}</USER_ID>
        <PASSWORD>%{password}</PASSWORD>
        <TX_CODE>%{tx_code}</TX_CODE>
        <LANGUAGE>CN</LANGUAGE>
        <TX_INFO>
          <Mnplt_Tp_Ind>1</Mnplt_Tp_Ind>
          <CoPlf_ID>%{CoPlf_ID}</CoPlf_ID>
          <Acq_Mrch_TpCd>01</Acq_Mrch_TpCd>
          <YSTng_AccNo>%{YSTng_AccNo}</YSTng_AccNo>
          <LglPsn_Crdt_No>%{LglPsn_Crdt_No}</LglPsn_Crdt_No>
          <LgPsRprNm>%{LgPsRprNm}</LgPsRprNm>
          <Id_Inf_No>%{Id_Inf_No}</Id_Inf_No>
          <Acq_Mrch_Chn_Nm>%{Acq_Mrch_Chn_Nm}</Acq_Mrch_Chn_Nm>
          <Acq_Mrch_CtcPsn_Nm>%{Acq_Mrch_CtcPsn_Nm}</Acq_Mrch_CtcPsn_Nm>
          <Mrch_CtcPsn_MblPh_No>%{Mrch_CtcPsn_MblPh_No}</Mrch_CtcPsn_MblPh_No>
          <Oprt_Area_Nm>%{Oprt_Area_Nm}</Oprt_Area_Nm>
          <Store_Adr>%{Store_Adr}</Store_Adr>
          <Elc_Mrch_Idy_CgyCd>%{Elc_Mrch_Idy_CgyCd}</Elc_Mrch_Idy_CgyCd>
          <ElcMrchIdyCgySubCgyCd>%{ElcMrchIdyCgySubCgyCd}</ElcMrchIdyCgySubCgyCd>
          <Rvl_Rcrd_Num_1>1</Rvl_Rcrd_Num_1>
          <POS_LIST>
            <Wbt_Cnter_Nm>%{Wbt_Cnter_Nm}</Wbt_Cnter_Nm>
            <Setl_AccNo_Ind>%{Setl_AccNo_Ind}</Setl_AccNo_Ind>
            <Setl_Py_AccNo>%{Setl_Py_AccNo}</Setl_Py_AccNo>
            <Setl_Py_AccNm>%{Setl_Py_AccNm}</Setl_Py_AccNm>
          </POS_LIST>
          <Rvl_Rcrd_Num_3>4</Rvl_Rcrd_Num_3>
          <RATE_LIST>
            <Acq_CmsnChrgRate_TpCd>WH</Acq_CmsnChrgRate_TpCd>
            <Fst_Lvl_HdCg_Rate>%{rate}</Fst_Lvl_HdCg_Rate>
          </RATE_LIST>
          <RATE_LIST>
            <Acq_CmsnChrgRate_TpCd>WD</Acq_CmsnChrgRate_TpCd>
            <Fst_Lvl_HdCg_Rate>%{rate}</Fst_Lvl_HdCg_Rate>
          </RATE_LIST>
          <RATE_LIST>
            <Acq_CmsnChrgRate_TpCd>ZH</Acq_CmsnChrgRate_TpCd>
            <Fst_Lvl_HdCg_Rate>%{rate}</Fst_Lvl_HdCg_Rate>
          </RATE_LIST>
          <RATE_LIST>
            <Acq_CmsnChrgRate_TpCd>ZD</Acq_CmsnChrgRate_TpCd>
            <Fst_Lvl_HdCg_Rate>%{rate}</Fst_Lvl_HdCg_Rate>
          </RATE_LIST>
        </TX_INFO>
      </TX>
    EOH

    # CCB_ACCOUNTS = [
    #   { acc_no: '44201007500052505240', acc_name: '深圳市普尔瀚达科技有限公司' },
    #   { acc_no: '44001580206053005661', acc_name: '中山市奈瑞儿美容有限公司' },
    #   { acc_no: '44201509700052519952', acc_name: '深圳文先国际货运代理有限公司' },
    #   { acc_no: '44201592500052521072', acc_name: '深圳市中科维宁科技有限公司' },
    #   { acc_no: '44250100010300000906', acc_name: '深圳市云五贸易有限公司' },
    #   { acc_no: '44250100003200000292', acc_name: '深圳市玄坤生物技术有限公司' },
    #   { acc_no: '44250100008800000473', acc_name: '深圳市翔达泰贸易有限公司' },
    #   { acc_no: '44250100003600000463', acc_name: '深圳纽兰健康服务有限公司' },
    #   { acc_no: '44250100000800000762', acc_name: '深圳市贸利贸易有限公司' },
    #   { acc_no: '44201538900052516636', acc_name: '深圳市华音世纪文化传播有限公司' },
    #   { acc_no: '44250100010300000909', acc_name: '深圳市洪堡贸易有限公司' },
    #   { acc_no: '44250100002300000720', acc_name: '深圳市涵扬科技有限公司' },
    #   { acc_no: '44001581301053008038', acc_name: '奈瑞儿塑身美颜连锁股份有限公司' },
    #   { acc_no: '44050158020600000177', acc_name: '奈瑞儿塑身美颜连锁(深圳)有限公司' },
    #   { acc_no: '44001580206053005678', acc_name: '奈瑞儿塑身美颜连锁（佛山）有限公司' },
    #   { acc_no: '44001580206053002309', acc_name: '奈瑞儿塑身美颜连锁(东莞)有限公司' },
    #   { acc_no: '44001580206053005685', acc_name: '奈瑞儿塑身美颜（珠海）有限公司' },
    #   { acc_no: '15050161665600000207', acc_name: '呼伦贝尔市康泰电子科技有限公司' },
    #   { acc_no: '15050161664400000120', acc_name: '呼伦贝尔市恒石商贸有限公司' },
    #   { acc_no: '23050186535400000036', acc_name: '哈尔滨雪灵琴贸易有限公司' },
    #   { acc_no: '44050149021100000024', acc_name: '广州我的免费网信息科技有限公司' },
    #   { acc_no: '44050158130100000305', acc_name: '广州市泰雅投资管理有限公司' },
    #   { acc_no: '44050158010700000292', acc_name: '广州市暴风云科技有限公司' },
    #   { acc_no: '44050158010800000140', acc_name: '广州国祉投资有限公司' },
    #   { acc_no: '21250169000100000541', acc_name: '大连和溢轩科技有限公司' },
    # ]

    put '/:merchant_id/ccb' do |mid|
      pooul_user_only!
      m = Merchant.find(mid)

      unless check_blank?(
        m.owner[:idcard_num],
        m.owner[:name],
        m.corporate[:license_num],
        m.corporate[:full_name],
        m.business[:short_name],
        (m.business[:province] + m.business[:urbn] + m.business[:area] + m.business[:address]),
        m.ccb_info[:Elc_Mrch_Idy_CgyCd],
        m.ccb_info[:ElcMrchIdyCgySubCgyCd],
        m.ccb_info[:wx_rate]
      )
        halt_err :incomplete_info
      end
      ccb_account = BankCard.where(merchant_id: mid).desc(:priority).first
      data = {
        request_sn: rand(1000000000000000..9999999999999999),
        cust_id: '584000000005', # 开户的服务商商户号，固定
        user_id: 'sys', # 开户的服务商操作员，固定
        password: 'you456', # 开户的服务商操作员密码，固定
        tx_code: '5W3007',
        CoPlf_ID: '584000000005', # 开户的服务商商户号，固定
        YSTng_AccNo: '18028736087',
        LglPsn_Crdt_No: m.owner[:idcard_num],
        LgPsRprNm: m.owner[:name],
        Id_Inf_No: m.corporate[:license_num],
        Acq_Mrch_Chn_Nm: m.corporate[:full_name],
        Acq_Mrch_CtcPsn_Nm: m.owner[:name],
        Mrch_CtcPsn_MblPh_No: '18028736087',
        Oprt_Area_Nm: m.business[:short_name],
        Store_Adr: m.business[:province] + m.business[:urbn] + m.business[:area] + m.business[:address],
        Elc_Mrch_Idy_CgyCd: m.ccb_info[:Elc_Mrch_Idy_CgyCd],
        ElcMrchIdyCgySubCgyCd: m.ccb_info[:ElcMrchIdyCgySubCgyCd],
        Wbt_Cnter_Nm: m._id,
        Setl_AccNo_Ind: '01', # 开户结算信息用普尔的
        Setl_Py_AccNo: ccb_account[:account_num],
        Setl_Py_AccNm: ccb_account[:owner_name],
        rate: (m.ccb_info[:wx_rate].to_d / 100)
      }
      xml = format(INSERT_TPL, data).encode('GBK')
      resp = HTTParty.post 'http://47.112.28.215:9999', body: { requestXml: xml }, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
      r = Hash.from_xml resp.body
      if r['TX']['RETURN_CODE'] == '000000'
        m.update('ccb_info.resp' => r['TX'])
        halt_ok
      else
        halt_err msg: r['TX']['RETURN_MSG']
      end
    end

    SEARCH_TPL = <<~EOH
      <?xml version="1.0" encoding="GB2312" standalone="yes"?>
      <TX>
        <REQUEST_SN>%{request_sn}</REQUEST_SN>
        <CUST_ID>%{cust_id}</CUST_ID>
        <USER_ID>%{user_id}</USER_ID>
        <PASSWORD>%{password}</PASSWORD>
        <TX_CODE>%{tx_code}</TX_CODE>
        <LANGUAGE>CN</LANGUAGE>
        <TX_INFO>
          <Mrch_ID>%{mrch_id}</Mrch_ID>
          <OriOvrlsttnEV_Trck_No>%{ori_trck_no}</OriOvrlsttnEV_Trck_No>
        </TX_INFO>
      </TX>
    EOH

    get '/:merchant_id/ccb' do |mid|
      pooul_user_only!
      m = Merchant.find(mid)

      mch_id = m.ccb_info[:resp][:TX_INFO][:Mrch_ID] rescue nil
      trck_no = m.ccb_info[:resp][:TX_INFO][:OriOvrlsttnEV_Trck_No] rescue nil
      unless check_blank?(mch_id, trck_no)
        halt_err :incomplete_info
      end

      data = {
        request_sn: rand(1000000000000000..9999999999999999),
        cust_id: '584000000005', # 开户的服务商商户号，固定
        user_id: 'sys', # 开户的服务商操作员，固定
        password: 'you456', # 开户的服务商操作员密码，固定
        tx_code: '5W3008',
        mrch_id: mch_id,
        ori_trck_no: trck_no
      }

      xml = format(SEARCH_TPL, data)#.encode('GBK')
      resp = HTTParty.post 'http://47.112.28.215:9999', body: { requestXml: xml }, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
      r = Hash.from_xml resp.body
      if r['TX']['RETURN_CODE'] == '000000'
        m.update('ccb_info.status' => r['TX']['TX_INFO']['ApRlt_Ind'].to_i)
        halt_ok data: { status: r['TX']['TX_INFO']['ApRlt_Ind'].to_i }
      else
        halt_err msg: r['TX']['RETURN_MSG']
      end
    end

    # CCB_NOTIFY_TPL = <<~EOH
    #   <?xml version="1.0" encoding="GB2312" standalone="yes"?>
    #   <TX>
    #     <REQUEST_SN>%{request_sn}</REQUEST_SN>
    #     <CUST_ID>%{cust_id}</CUST_ID>
    #     <USER_ID>%{user_id}</USER_ID>
    #     <PASSWORD>%{password}</PASSWORD>
    #     <TX_CODE>%{tx_code}</TX_CODE>
    #     <LANGUAGE>CN</LANGUAGE>
    #     <TX_INFO>
    #       <POS_ID>%{pos_id}</POS_ID>
    #       <LIST>
    #         <EC_CgyCd>0003</EC_CgyCd>
    #         <Rsrv_Fld_2>http://api.pooul.com/v2/notifies/ns/pay_order/ccb/notify</Rsrv_Fld_2>
    #       </LIST>
    #     </TX_INFO>
    #   </TX>
    # EOH

    # post '/:merchant_id/ccb_notify' do |mid|
    #   pooul_user_only!
    #   m = Merchant.find(mid)

    #   pos_id = m.ccb_info[:resp][:TX_INFO][:POS_LIST][:POS_ID] rescue nil
    #   unless check_blank?(pos_id)
    #     halt_err :incomplete_info
    #   end

    #   data = {
    #     request_sn: rand(1000000000000000..9999999999999999),
    #     cust_id: '584000000005', # 开户的服务商商户号，固定
    #     user_id: 'sys', # 开户的服务商操作员，固定
    #     password: 'OI02uXD53', # 开户的服务商操作员密码，固定
    #     tx_code: '5W101A',
    #     pos_id: pos_id
    #   }

    #   xml = format(CCB_NOTIFY_TPL, data)#.encode('GBK')
    #   resp = HTTParty.post 'http://211.154.135.44:9090', body: { requestXml: xml }, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
    #   r = Hash.from_xml resp.body
    #   if r['TX']['RETURN_CODE'] == '000000'
    #     halt_ok
    #   else
    #     halt_err msg: r['TX']['RETURN_MSG']
    #   end
    # end

    # QUERY_CCB_NOTIFY_TPL = <<~EOH
    #   <?xml version="1.0" encoding="GB2312" standalone="yes"?>
    #   <TX>
    #     <REQUEST_SN>%{request_sn}</REQUEST_SN>
    #     <CUST_ID>%{cust_id}</CUST_ID>
    #     <USER_ID>%{user_id}</USER_ID>
    #     <PASSWORD>%{password}</PASSWORD>
    #     <TX_CODE>%{tx_code}</TX_CODE>
    #     <LANGUAGE>CN</LANGUAGE>
    #     <TX_INFO>
    #       <POS_ID>%{pos_id}</POS_ID>
    #     </TX_INFO>
    #   </TX>
    # EOH

    # get '/:merchant_id/ccb_notify' do |mid|
    #   pooul_user_only!
    #   m = Merchant.find(mid)

    #   pos_id = m.ccb_info[:resp][:TX_INFO][:POS_LIST][:POS_ID] rescue nil
    #   unless check_blank?(pos_id)
    #     halt_err :incomplete_info
    #   end

    #   data = {
    #     request_sn: rand(1000000000000000..9999999999999999),
    #     cust_id: '584000000005', # 开户的服务商商户号，固定
    #     user_id: 'sys', # 开户的服务商操作员，固定
    #     password: 'OI02uXD53', # 开户的服务商操作员密码，固定
    #     tx_code: '5W1019',
    #     pos_id: pos_id
    #   }

    #   xml = format(QUERY_CCB_NOTIFY_TPL, data)#.encode('GBK')
    #   resp = HTTParty.post 'http://211.154.135.44:9090', body: { requestXml: xml }, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
    #   r = Hash.from_xml resp.body
    #   if r['TX']['RETURN_CODE'] == '000000'
    #     halt_ok data: r['TX']['TX_INFO']
    #   else
    #     halt_err msg: r['TX']['RETURN_MSG']
    #   end
    # end

  end
end
