# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_Bindings < AppBase

    before do
      login_required!
    end

    # 普尔用户为POS用户或Voice用户删除绑定
    delete '/user_merchants' do
      pooul_user_only!

      u = User::PosUser.where(_id: @t[:user_id]).first
      u = User::VoiceUser.find(@t[:user_id]) if u.blank?
      @t[:merchant_ids].each do |mid|
        MerchantUserBinding.where(merchant_id: mid, user_id: u.id).destroy
      end
      u.update(curr_merchant_id: nil)

      halt_ok
    end

    delete '/:id' do |id|
      privs_required! curr_mid, 'Binding/d'
      arr = curr_merchant.descendant_ids << curr_mid
      mub = MerchantUserBinding.where(id: id, :merchant_id.in => arr).first
      mub.user&.update(curr_merchant_id: nil) # 如果mub是nil，则会报错
      mub.destroy
      halt_ok
    end

    put '/:id' do |id|
      b = MerchantUserBinding.find(id)
      privs_required! b[:merchant_id], 'Binding/u'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(b[:merchant_id])
      b.user.update!(user_name: @t.delete(:user_name)) if @t[:user_name].present? && @t[:user_name] != b.user[:user_name]
      b.user.update!(mobile: @t.delete(:mobile)) if @t[:mobile].present? && @t[:mobile] != b.user[:mobile]
      b.update @t
      halt_ok
    end

    put '/:id/change_passwrod' do |id|
      arr = curr_merchant.descendant_ids
      mub = MerchantUserBinding.where(id: id, :merchant_id.in => arr).first
      if PasswordRegexp.match(@t[:password])
        mub.user.update!(password: @t[:password])
        halt_ok
      else
        halt_err :password_format_err
      end
    end

    # post '/privs_fix' do
    #   bs = BindingCode.in(id: @t[:ids]).all
    #   bs.update_all(self_privs: [0], desc_privs: [0])
    #   halt_ok
    # end

    # binding 记录的搜索
    post '/search' do
      # privs_required! curr_mid, 'Binding/u'
      pooul_user_only!

      start_at = @t.delete(:created_at_start) if @t && @t[:created_at_start]
      end_at = @t.delete(:created_at_end) if @t && @t[:created_at_end]

      qable = MerchantUserBinding.includes(:merchant).in(merchant_id: curr_merchant.descendant_ids).where(@t)

      qable = qable.where(created_at: { '$gte' => start_at }) if start_at
      qable = qable.where(created_at: { '$lte' => end_at }) if end_at

      halt_ok data: page(qable).map{ |mub| mub.as_json.merge(business_short_name: mub.merchant.dig(:business, :short_name)) }
    end

    # 当前用户所绑定的商户的搜索
    get '/binded_merchants' do
      qable = curr_user.binded_merchants
      halt_ok data: qable
    end

    # 查询已绑定用户
    get '/binded_users' do
      mid = poc_merchant.id
      privs_required! mid, 'Binding/r'
      qable = MerchantUserBinding.where(merchant_id: mid)
      # uids = qable.pluck :user_id
      data = qable.inj_info!(:user).map do |d|
        d[:user_info] = d[:user_info]&.slice(:login_name, :user_name, :mobile, :email, :nick_name, :real_name)
        d
      end
      halt_ok data: data
    end

    # 添加新的绑定用户，添加副手
    post '/bind_user' do
      m = poc_merchant
      # 查看是否有管理员
      # is_admin = MerchantUserBinding.where(merchant_id: m.id).first.present? ? (@t[:is_admin] ? true : false) : true
      # 20200612 如果是本级，则管理用户时无法添加管理员，如果是下级，那么只能添加管理员
      is_admin = m.id == curr_mid ? false : true
      # 创建用户
      if @t[:user_name].present?
        u = User::CustomerUser.where(user_name: @t[:user_name]).first
        if u.present?
          # real_name存在时，判断是否一致
          halt_err :real_name_diff if @t[:real_name].present? && u[:real_name].present? && @t[:real_name] != u[:real_name]
        else
          u = User::CustomerUser.create!(user_name: @t[:user_name], password: 'pooul888')
        end
        u.update(curr_merchant_id: m.id, real_name: @t[:real_name])
        @t[:mobile] = u.mobile
      else
        u = User::CustomerUser.where(mobile: @t[:mobile]).first
        if u.present?
          # real_name存在时，判断是否一致
          halt_err :real_name_diff if @t[:real_name].present? && u[:real_name].present? && @t[:real_name] != u[:real_name]
        else
          u = User::CustomerUser.create!(mobile: @t[:mobile])
        end
        u.update(curr_merchant_id: m.id, real_name: @t[:real_name])
      end
      # 创建绑定
      doc = { merchant_id: m.id, user_id: u.id, is_admin: is_admin }
      # 如果是非管理员，就要看具体有哪些权限，并且加一个名称
      doc.merge!(@t.slice(:name, :lack_privs)) unless is_admin
      MerchantUserBinding.create!(doc)
      # if m[:platform_merchant_id] && @t[:mobile] # 是核心企业时我才发送短信
      #   # Job::NoticeSms.make_job({ mobile: @t[:mobile], notice_type: 5, platform_short_name: m.platform_merchant[:business][:short_name], user_name: @t[:mobile] })
      #   Job::NoticeSms.make_job({ mobile: @t[:mobile], notice_type: 4, merchant_id: m.id })
      # end
      m.send_notice(@t[:mobile]) if @t[:mobile].present?
      halt_ok
    end

    # 为商户添加管理员
    post '/add_user' do
      m = poc_merchant
      # 创建用户
      u = User::CustomerUser.where(mobile: @t[:mobile]).first
      u = User::CustomerUser.create!(mobile: @t[:mobile]) unless u.present?
      u.update(curr_merchant_id: m.id)
      # 查找codes
      rt = RoleTemplate.find(@t[:role_template_id])
      # 创建绑定
      doc = { merchant_id: m.id, user_id: u.id }
      MerchantUserBinding.where(doc).first_update_or_create!({ name: rt.name, codes: rt.codes })
      # if m[:platform_merchant_id] # 是核心企业时我才发送短信
      #   # Job::NoticeSms.make_job({ mobile: @t[:mobile], notice_type: 5, platform_short_name: m.platform_merchant[:business][:short_name], user_name: @t[:mobile] })
      #   Job::NoticeSms.make_job({ mobile: @t[:mobile], notice_type: 4, merchant_id: m.id })
      # end
      m.send_notice(@t[:mobile]) if @t[:mobile].present?
      halt_ok
    end

    # 绑定loan_user
    post '/bind_loan_user' do
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
      m = Merchant.find(params[:merchant_id])
      pm = m.platform_merchant
      MerchantUserBinding.create!(merchant_id: m.id, user_id: pm[:loan][:jsjf_user_id], expired_at: (Time.current.to_i + pm[:loan][:jsjf_expire].to_i))
      halt_ok
    end

    # 查询已绑定用户中有某些权限的
    post '/has_priv' do
      # if curr_merchant.partner_merchant?
      #   qable = MerchantUserBinding.where(merchant_id: curr_mid).where(desc_privs: { '$all' => @t[:privs] })
      # elsif curr_merchant.comm_merchant?
      #   qable = MerchantUserBinding.where(merchant_id: curr_mid).where(self_privs: { '$all' => @t[:privs] })
      # elsif curr_merchant.tenant_merchant?
      #   qable = MerchantUserBinding.where(merchant_id: curr_merchant.platform_merchant_id).where(desc_privs: { '$all' => @t[:privs] })
      # elsif curr_merchant.platform_merchant?
      #   qable = MerchantUserBinding.where(merchant_id: curr_mid).where(desc_privs: { '$all' => @t[:privs] })
      # end

      # m = Merchant.find(params[:merchant_id])

      halt_ok data: poc_merchant.notice_users(@t[:priv])
    end

    # 普尔用户为POS用户或Voice用户增加绑定
    post '/user_merchants' do
      pooul_user_only!

      u = User::PosUser.where(_id: @t[:user_id]).first
      u = User::VoiceUser.find(@t[:user_id]) if u.blank?
      @t[:merchant_ids].each do |mid|
        MerchantUserBinding.find_or_create_by(merchant_id: mid, user_id: u.id)
        u.update(curr_merchant_id: mid)
      end

      halt_ok
    end

    # 普通用户为当前商户添加Voice用户并增加绑定
    post '/bind_voice' do
      halt_err :not_tenant if !curr_merchant.tenant_merchant?
      old_user_name = @t.extract!(:old_user_name).to_h[:old_user_name]
      u = User::VoiceUser.where(user_name: old_user_name).first
      if u.present?
        u.update!(@t)
      else
        u = User::VoiceUser.create! @t
      end
      MerchantUserBinding.find_or_create_by(merchant_id: curr_mid, user_id: u.id)
      u.update(curr_merchant_id: curr_mid)

      halt_ok
    end

    # 查询当前商户绑定的Voice用户
    get '/bind_voice' do
      halt_err :not_tenant if !curr_merchant.tenant_merchant?
      u = User::VoiceUser.where(curr_merchant_id: curr_mid).first

      halt_ok data: u
    end

    # 查询单条绑定
    get '/:id' do |id|
      mub = MerchantUserBinding.find(id)
      check_is_internal(mub[:merchant_id])
      halt_ok data: mub.merge({
        merchant_info: mub.merchant,
        user_info: mub.user&.slice(:login_name, :user_name, :mobile, :email, :nick_name)
      })
    end

  end
end
