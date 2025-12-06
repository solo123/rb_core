#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns

  # 分销易sm2私钥文件
  PKEY_FILE = '/js/websites/data/platform_merchant_certs/%s.sm2'
  # 苏宁p12证书
  P12_FILE = '/js/websites/data/platform_merchant_certs/%s.p12'
  # 分销易pfx证书
  PFX_FILE = '/js/websites/data/platform_merchant_certs/%s.pfx'
  # 分销易pfx导出私钥
  ECP_PRI_KEY = '/js/websites/data/platform_merchant_certs/%s_key.pem'
  # 分销易pfx导出证书
  ECP_PUB_CRT = '/js/websites/data/platform_merchant_certs/%s_crt.pem'
  # 直销银行的sm2私钥文件
  DIRECT_SM2_FILE = '/js/websites/data/platform_merchant_direct_sm2/%s.sm2'
  # 直销银行的client_jks文件
  DIRECT_CLIENT_JKS_FILE = '/js/websites/data/platform_merchant_direct_client_jks/%s.jks'
  # # 直销银行的trust_jks文件
  DIRECT_TRUST_JKS_FILE = '/js/websites/data/platform_merchant_direct_trust_jks/%s.jks'

  class Merchant
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
    field :_id, type: String, default: ->{ rand(10**15...10**16).to_s }
    # field :_id, type: Integer, default: ->{ AutoIncId.get_next_by_date(self.class.name) }

    # field :share_key, type: String, default: ->{ SecureRandom.hex(20) }
    field :public_key, type: String
    # status: 5审核通过, 1入驻申请，2审核中，3审核失败，4商户停用，商户状态status为非0时禁止使用交易接口
    field :status, type: Integer, default: 5

    field :arrears, type: Boolean

    # field :parent_id, type: String
    field :level_code, type: String #用户层级的识别代码, 3位base64 chars
    # attr_readonly :level_code#,:parent_id,# :share_key

    # field :business, type: Hash, default: {}
    # field :corporate, type: Hash, default: {}
    # field :owner, type: Hash, default: {}
    # field :partner_id, type: String

    # 角色
    # field :role, type: String # 角色设定
    #
    # as_json_filter without: %i[public_key zt_info]
    # as_json_filter methods: %i[parent_info]
    as_json_filter without: %i[public_key private_key cmbc_config zxzb_config ddsyt_config, skt_config snb_config, stzj_config yq_config], methods: %i[parent_info ecp_auto_redund]
    # has_one :cmbc_config
    # has_many :balances
    # has_many :pay_routes
    #

    # belongs_to :partner, index: true, :class_name => 'Ns::Merchant', :inverse_of => :sub_partners
    # has_many :sub_partners, :class_name => 'Ns::Merchant', :inverse_of => :partner

    # 行业模板
    belongs_to :industry_template

    belongs_to :parent, index: true, :class_name => 'Ns::Merchant', :inverse_of => :children
    has_many :children, :class_name => 'Ns::Merchant', :inverse_of => :parent

    has_many :audit_logs
    has_many :bank_cards
    has_many :merchant_fee_rates
    has_many :pay_orders
    has_many :pay_routes
    has_many :level_code_histories
    # has_many :pooul_bills

    has_one :merchant_config
    has_one :direct_before, :class_name => 'Ns::DirectBank::DirectBefore'
    has_one :direct_info, :class_name => 'Ns::DirectBank::DirectInfo'

    index_unique_sparse :level_code
    # index_unique_sparse 'cmbc_config.ecp_merchant_num'
    index_unique_sparse 'cmbc_yq.virtual_num'
    index({ sort: 1 })

    # after_save do |s|
    #   next unless s.dig(:cmbc_config, :ecp_private_key)
    #   fn = PKEY_FILE % s.id
    #   File.write(fn, s.cmbc_config[:ecp_private_key]) unless File.exists?(fn)
    # end

    STATUS = {
      1 => '入驻申请',
      2 => '审核中',
      3 => '审核失败',
      4 => '商户停用',
      5 => '审核通过',
    }

    before_create do |s|
      k = s[:parent_id].to_i == 0 ? '' : s.parent.level_code
      s[:level_code] = k + c64s(AutoIncId.get_next('level_code_' + k))
      if s[:platform_merchant_id].present?
        s[:sort] = AutoIncId.get_next('merchant_sort_' + s[:platform_merchant_id])
      end
      s[:desc_business] = false
      s[:desc_tenant] = false
    end

    after_create do |s|
      if s.pooul_merchant?
        s.create_merchant_config(desc: 1, template_id: 1)
      elsif s.partner_merchant?
        s.create_merchant_config(desc: 1, template_id: 1)
      elsif s.group_merchant?
        s.create_merchant_config(desc: 1, template_id: 1)
      elsif s.comm_merchant?
        s.create_merchant_config(desc: 0, template_id: 4, show_refund: true)
      elsif s.tenant_merchant?
        pm = s.platform_merchant
        s.create_merchant_config(
          desc: 0,
          template_id: 3,
          logo: pm.merchant_config[:logo],
          notify_url: pm.merchant_config[:notify_url],
          level: s.my_level - pm.my_level,
          level_name: (pm.merchant_config.level_names[s.my_level - pm.my_level - 1] rescue nil),
          need_identify: pm.merchant_config.try(:need_identify),
          must_attach: pm.merchant_config.try(:must_attach),
          is_credit: pm.merchant_config.try(:is_credit),
        )
        # 20201123 add 更新是否有下级业务层级
        bp = business_parent
        bp.update!(desc_business: true) if bp && self[:business_type] && !(bp[:desc_business])
        bp.update!(desc_tenant: true) if bp && !(self[:business_type]) && !(bp[:desc_tenant])
      elsif s.platform_merchant?
        s.create_merchant_config(desc: 1, template_id: 2, show_refund: true)
      end
      # 创建一条level_code的历史记录，以备后续更换父级用
      s.level_code_histories.create!(level_code: s.level_code, start_at: s.created_at)
      # 20200828 add 新增时如果有行业模板，需增加对应行业模板使用数
      if s.platform_merchant?
        if s[:industry_template_id].present?
          IndustryTemplate.find(s[:industry_template_id]).inc(use_count: 1)
        else
          IndustryTemplate.find_by(is_default: true).inc(use_count: 1)
        end
      end
    end

    after_update do |s|
      if level_code_changed?
        t = Time.now
        s.level_code_histories.where(end_at: nil).first.update(end_at: t)
        s.level_code_histories.create!(level_code: s.level_code, start_at: t)
        # 20201127 add 更新了父级时，需要更新desc_business和desc_tenant
        if s.tenant_merchant?
          bpw = business_parent_was
          bpw.update!(desc_business: false) if !(bpw.descendants.where(business_type: true).exists?) if bpw.present? && self[:business_type]
          bpw.update!(desc_tenant: false) if !(bpw.descendants.where(business_type: { '$ne' => true }).exists?) if bpw.present? && !(self[:business_type])
          bp = business_parent
          bp.update!(desc_business: true) if bp && self[:business_type] && !(bp[:desc_business])
          bp.update!(desc_tenant: true) if bp && !(self[:business_type]) && !(bp[:desc_tenant])
        end
      end
      # 20200828 add 更改了行业模板，则对应行业模板要更改使用数
      if s.platform_merchant? && industry_template_id_changed?
        if s.industry_template_id_was.present?
          IndustryTemplate.find(s.industry_template_id_was).inc(use_count: -1)
        else
          IndustryTemplate.find_by(is_default: true).inc(use_count: -1)
        end
        if s[:industry_template_id].present?
          IndustryTemplate.find(s[:industry_template_id]).inc(use_count: 1)
        else
          IndustryTemplate.find_by(is_default: true).inc(use_count: 1)
        end
      end
    end

    LICENSE_TYPE = {
      1 => '企业',
      2 => '个体工商户',
      3 => '个人'
    }

    T64 = [*'0'..'9', *'a'..'z', *'A'..'Z', '-', '_']
    def c64s(n)
      s = format('%018b', n)
      app_raise :level_code_too_long if s.size != 18
      r = +''
      3.times { |i| r << T64[s[6 * i, 6].to_i(2)] }
      r
    end

    def change_parent(p_id)
      update(parent_id: p_id)
      k = parent.reload.level_code
      update(level_code: k + c64s(AutoIncId.get_next('level_code_' + k)))

      child_p_id = self.id
      children.each do |child|
        # child_k = reload.level_code
        # child.update(level_code: child_k + c64s(AutoIncId.get_next('level_code_' + child_k)))
        child.change_parent(child_p_id)
      end
    end

    # S_POINT = ('20180717'.to_time.to_f.to_d * 1000).to_i
    # def rnd_mid
    #   ((Time.current.to_f.to_d * 1000).to_i - S_POINT).to_s + rand(10000..99999).to_s
    # end

    def self.can_use
      # ne(status: 4)
      where(status: 5)
    end

    KEY_TEMPL ={
      public: "-----BEGIN PUBLIC KEY-----\n%s\n-----END PUBLIC KEY-----",
      private: "-----BEGIN RSA PRIVATE KEY-----\n%s\n-----END RSA PRIVATE KEY-----"
    }

    def build_rsa_key(content, type: 'public')
      s = content.chars.each_slice(64).map {|e| e.join }.join "\n"
      rsa_key_str = format(KEY_TEMPL[type.to_sym], s)
      OpenSSL::PKey::RSA.new rsa_key_str
    end

    PUB_KEYS_CACHE = {}
    def get_public_key
      m = use_shared? ? platform_merchant : self
      # build_rsa_key(m[:public_key]) if m[:public_key].present?
      PUB_KEYS_CACHE[m.id] ||= build_rsa_key(m[:public_key]) if m[:public_key].present?
    end

    def get_private_key
      m = self === TenantMerchant ? platform_merchant : self
      m.try(:private_key)
    end

    def use_shared?
      TenantMerchant === self #&& platform_merchant&.desc_shared
    end

    # 删除绑定关系
    def delete_bindeds
      MerchantUserBinding.where(merchant_id: id).each do |mub|
        mub.user.update(curr_merchant_id: nil) # 如果mub是nil，则会报错
        mub.destroy
      end
    end

    # def pay_rates(pay_type) #[platform_settle_rate, tenant_settle_rate]
    #   mr = MerchantFeeRate.find_by(merchant_id: id, pay_type: pay_type) rescue nil
    #   if TenantMerchant === self
    #     mr_p = MerchantFeeRate.find_by(merchant_id: self[:platform_merchant_id], pay_type: pay_type)
    #     {
    #       platform_settle_rate: mr_p[:settle_rate],
    #       tenant_settle_rate: mr.dig(:tenant_settle_rate) || mr_p[:tenant_settle_rate]
    #     }
    #   else
    #     {
    #       platform_settle_rate: mr[:settle_rate],
    #       tenant_settle_rate: mr[:settle_rate]
    #     }
    #   end
    # end

    def basic_info
      {
        merchant_id:         self.id,
        partner_mch_id:      self.try(:partner_mch_id),
        rent_sign:           self.try(:rent_sign),
        business_short_name: self.dig(:business, :short_name),
        owner_name:          self.dig(:owner, :name),
        owner_mobile:        self.dig(:owner, :mobile),
        corporate_full_name: self.dig(:corporate, :full_name)
      }.compact_blank
    end

    def parent_info
      {
        merchant_id:         parent.try(:_id),
        partner_mch_id:      parent.try(:partner_mch_id),
        rent_sign:           parent.try(:rent_sign),
        business_short_name: parent.dig(:business, :short_name),
        owner_name:          parent.dig(:owner, :name),
        owner_mobile:        parent.dig(:owner, :mobile),
        corporate_full_name: parent.dig(:corporate, :full_name)
      }.compact_blank
    end

    def get_fund_acc
      if self[:cmbc_info].present?
        self[:cmbc_info][:fundAcc]
      elsif self[:zxzb_info].present?
        self[:zxzb_info][:fundAcc]
      elsif self[:ddsyt_info].present?
        self[:ddsyt_info][:fundAcc]
      elsif self[:skt_info].present?
        self[:skt_info][:fundAcc]
      elsif self[:snb_info]
        self[:snb_info][:acctNbr]
      elsif self[:cmbc_yq]
        self[:cmbc_yq][:virtual_num]
      else
        nil
      end
    end

    def get_fund_acc_name
      if self[:cmbc_info].present?
        self[:cmbc_info][:fundAccName]
      elsif self[:zxzb_info].present?
        self[:zxzb_info][:fundAccName]
      elsif self[:ddsyt_info].present?
        self[:ddsyt_info][:fundAccName]
      elsif self[:skt_info].present?
        self[:skt_info][:fundAccName]
      elsif self[:snb_info]
        self[:snb_info][:acctName]
      elsif self[:cmbc_yq]
        self[:cmbc_yq][:virtual_name]
      else
        nil
      end
    end

    def ecp_auto_redund
      self.dig(:cmbc_config, :auto_redund)
    end

    def get_yq_config
      (tenant_merchant? ? platform_merchant : self)[:yq_config]
    end

    def setup_account_condition?
      dig(:cmbc_config, :ecp_private_key).present? || dig(:zxzb_config, :ecp_private_key).present? || dig(:ddsyt_config, :ecp_private_key).present? || dig(:skt_config, :ecp_private_key).present? || dig(:snb_config, :private_key).present? || dig(:stzj_config, :merchant_no).present? || dig(:cmbc_yq, :acnt_no).present?
    end

    def cmbc_setup_account_condition?
      tenant_merchant? && platform_merchant&.dig(:cmbc_config, :ecp_private_key).present?
    end

    def zxzb_setup_account_condition?
      tenant_merchant? && platform_merchant&.dig(:zxzb_config, :ecp_private_key).present?
    end

    def ddsyt_setup_account_condition?
      tenant_merchant? && platform_merchant&.dig(:ddsyt_config, :ecp_private_key).present?
    end

    def skt_setup_account_condition?
      tenant_merchant? && platform_merchant&.dig(:skt_config, :ecp_private_key).present?
    end

    def snb_setup_account_condition?
      tenant_merchant? && platform_merchant&.dig(:snb_config, :private_key).present?
    end

    def stzj_setup_account_condition?
      tenant_merchant? && platform_merchant&.dig(:stzj_config, :merchant_no).present?
    end

    def cmbc_yq_account_condition?
      tenant_merchant? && platform_merchant&.dig(:cmbc_yq, :acnt_no).present?
    end

    def my_level
      level_code.size / 3
    end

    # warn: root使用此方法会出错
    def root_merchant
      root_merchant? ? self : self.class.find_by(level_code: level_code.first(3))
    end

    def root_merchant?
      level_code.size == 3
    end

    def tenant_merchant?
      TenantMerchant === self
    end

    def platform_merchant?
      PlatformMerchant === self
    end

    def comm_merchant?
      CommMerchant === self
    end

    def partner_merchant?
      PartnerMerchant === self
    end

    def pooul_merchant?
      PooulMerchant === self
    end

    def group_merchant?
      GroupMerchant === self
    end

    def user_ids
      @js_user_ids ||= MerchantUserBinding.where(merchant_id: id).pluck :user_id
    end

    def binded_users
      User.in(id: user_ids)
    end

    def direct_binded?(user_or_id)
      user_ids.include? user_or_id.to_param.to_i
    end

    def descendant_regexp
      /^#{level_code}.+/  #base64 chars
    end

    # LEVEL_CODE_REG = /^#{level_code}\d+/
    def ancestor_of?(merchant_or_id)
      m = Merchant === merchant_or_id ? merchant_or_id : Merchant.find(merchant_or_id)
      m[:level_code].match? descendant_regexp
    end

    def can_use_descendant_ids
      can_use_descendants.pluck(:id)
    end

    def can_use_descendants
      Merchant.can_use.where(level_code: descendant_regexp)
    end

    def descendants
      Merchant.where(level_code: descendant_regexp)
    end

    def descendants_and_self
      Merchant.where(level_code: /^#{level_code}/)
    end

    def descendant_ids
      @js_descendant_ids ||= descendants.pluck(:id)
    end

    def internal_ids
      case self
      when TenantMerchant
        platform_merchant.descendant_ids << platform_merchant.id
      when PlatformMerchant
        descendant_ids << self.id
      else
        [self.id]
      end
    end

    def internal_parents
      # docs = []
      # (1...(level_code.length / 3)).each do |i|
      #   docs << { level_code: level_code[0, (i * 3)] }
      # end
      # Merchant.or(*docs).in(_type: ['Ns::PlatformMerchant', 'Ns::TenantMerchant'])
      lcs = []
      (1...(level_code.length / 3)).each do |i|
        lcs << level_code[0, (i * 3)]
      end
      Merchant.in(level_code: lcs, _type: ['Ns::PlatformMerchant', 'Ns::TenantMerchant'])
    end

    def internal_pay_routes pay_type
      merchants = self.internal_parents.pluck(:level_code, :id).to_a.sort{ |x, y| y[0].length <=> x[0].length }.to_h
      mids = merchants.values
      q = { pay_type: pay_type, :merchant_id.in => mids }
      prs = PayRoute.enabled.where(q).all
      if prs.length > 0
        return prs.first if prs.length == 1
        mids.each do |mid|
          pr = prs.select{ |route| route.merchant_id == mid }.first
          return pr if pr.present?
        end
      end
      return nil
    end

    def parent_ids
      docs = []
      (1...(level_code.length / 3)).each do |i|
        docs << { level_code: level_code[0, (i * 3)] }
      end
      Merchant.or(*docs).pluck(:_id)
    end

    # 找出上一级合作伙伴，慎用，因为所有上级都不是合作伙伴会返回nil
    def partner_parent
      m = self
      (level_code.length / 3 - 1).times do
        return m.parent if m.parent.partner_merchant?
        m = m.parent
      end
      nil
    end

    # 找出上一级业务层级，慎用，因为所有上级都不是业务层级会返回nil
    def business_parent
      m = self
      (level_code.length / 3 - 1).times do
        break unless m.parent.tenant_merchant? # 如果查到了非入驻商户，则不需要再往上查询了
        return m.parent if m.parent[:business_type]
        m = m.parent
      end
      nil
    end

    # 在level_code发生变更时，找出曾经的上一级业务层级，慎用，因为所有上级都不是业务层级会返回nil
    def business_parent_was
      m = self
      (level_code_was.length / 3 - 1).times do
        break unless m.parent.tenant_merchant? # 如果查到了非入驻商户，则不需要再往上查询了
        return m.parent if m.parent[:business_type]
        m = m.parent
      end
      nil
    end

    # 查询相关的关联商户id
    def relate_merchant_ids
      MerchantRelation.where(up_merchant_id: id).pluck(:sub_merchant_id).to_a
    end

    # 查询相关的被关联商户id
    def related_merchant_ids
      MerchantRelation.where(sub_merchant_id: id).pluck(:up_merchant_id).to_a
    end

    # 查找具有某种权限的已绑定user，主要用于退款申请的通知
    def notice_users priv
      p_ids = parent_ids
      qable = MerchantUserBinding.or(
        { receive_notice: true, merchant_id: self.id, self_privs: priv },
        { receive_notice: true, merchant_id: self.id, self_privs: 0 },
        { receive_notice: true, merchant_id: { "$in" => p_ids }, desc_privs: priv },
        { receive_notice: true, merchant_id: { "$in" => p_ids }, desc_privs: 0 }
      )
      uids = qable.pluck :user_id
      User.in(_id: uids).where(wechat_identify: true)
    end

    # 查下几级商户的正则
    def next_regexp count = 1
      /^#{level_code}.{#{count * 3}}$/
    end

    # 下一级所有商户
    def next_level
      Merchant.where(level_code: next_regexp)
    end

    # 下两级所有商户
    def next_two_level
      Merchant.where(level_code: next_regexp(2))
    end

    # 为商户添加管理员
    def add_manager user_info = nil
      if self[:role_template_id].present? && user_info.present? && user_info[:user_name].present?
        rt = RoleTemplate.find(self[:role_template_id])
        u = User::CustomerUser.where(user_name: user_info[:user_name]).first
        u = User::CustomerUser.create!(user_info.slice(:user_name, :password)) unless u.present?
        u.update(curr_merchant_id: self.id)
        MerchantUserBinding.create!(merchant_id: self.id, user_id: u.id, is_admin: true)
        return
      end
      # 20190709 add 引用新的role_template，与老的权限方式共存
      if self[:role_template_id].present? && self[:owner][:mobile].present?
        rt = RoleTemplate.find(self[:role_template_id])
        u = User::CustomerUser.where(mobile: self[:owner][:mobile]).first
        u = User::CustomerUser.create!(mobile: self[:owner][:mobile], password: user_info.to_h[:password]) unless u.present?
        u.update(curr_merchant_id: self.id)
        MerchantUserBinding.create!(merchant_id: self.id, user_id: u.id, name: rt.name, codes: rt.codes)
        # if self[:platform_merchant_id] # 是核心企业时才发送短信
        #   # Job::NoticeSms.make_job({ mobile: self[:owner][:mobile], notice_type: 5, platform_short_name: self.platform_merchant[:business][:short_name], user_name: self[:owner][:mobile] })
        #   Job::NoticeSms.make_job({ mobile: u.mobile, notice_type: 4, merchant_id: self.id }) unless platform_merchant.merchant_config.try(:open_without_notice)
        # end
        send_notice
        return
      end

      if self[:role_id].present? && user_info.present? && user_info[:user_name].present?
        # 20190523 add 帝王特别处理，没有手机号，只有用户名密码
        u = User::CustomerUser.where(user_name: user_info[:user_name]).first
        u = User::CustomerUser.create!(user_info.slice(:user_name, :password)) unless u.present?
        u.update(curr_merchant_id: self.id)
        MerchantUserBinding.create!(merchant_id: self.id, user_id: u.id, is_admin: true)
        return
      end
      if self[:role_id].present? && self[:owner][:mobile].present?
        # 20190521 add 为商户添加管理员
        u = User::CustomerUser.where(mobile: self[:owner][:mobile]).first
        u = User::CustomerUser.create!(mobile: self[:owner][:mobile], password: user_info.to_h[:password]) unless u.present?
        u.update(curr_merchant_id: self.id)
        MerchantUserBinding.create!(merchant_id: self.id, user_id: u.id, is_admin: true)
        # if self[:platform_merchant_id] # 是核心企业时才发送短信
        #   # Job::NoticeSms.make_job({ mobile: self[:owner][:mobile], notice_type: 5, platform_short_name: self.platform_merchant[:business][:short_name], user_name: self[:owner][:mobile] })
        #   Job::NoticeSms.make_job({ mobile: self[:owner][:mobile], notice_type: 4, merchant_id: self.id }) unless platform_merchant.merchant_config.try(:open_without_notice)
        # end
        send_notice
        return
      end
    end

    def send_notice mobile = nil
      mobile = self.dig(:owner, :mobile) if mobile.blank?
      if self[:platform_merchant_id] && mobile # 是核心企业时我才发送短信
        pm_mc = platform_merchant.merchant_config
        if pm_mc.try(:new_sms) # 新版短信通知
          SmsJob.make_job(mobile: mobile, sms_type: 1, merchant_id: id)
        else # 旧版短信通知
          Job::NoticeSms.make_job(mobile: mobile, notice_type: 4, merchant_id: id) unless pm_mc.try(:open_without_notice)
        end
      end
    end

    # 平台商户或者管理层的入驻商户 更新旗下所有入驻商户的merchant_config
    def update_descendants_merchant_config param
      descendants.each do |tm|
        config = param.slice(:logo, :notify_url, :need_identify, :must_attach, :is_credit)
        # 入驻商户默认都是这个，有更新下级的参数传过来，则下级一并更新
        config.merge!(param.slice(:desc)) if param[:desc_batch]
        config.merge!(param.slice(:template_id)) if param[:template_id_batch]
        if self.tenant_merchant?
          pm = self.platform_merchant
          config.merge!({
            level: tm.my_level - pm.my_level,
            level_name: (pm.merchant_config.level_names[tm.my_level - pm.my_level - 1] rescue nil)
          })
        elsif self.platform_merchant?
          config.merge!({
            level: tm.my_level - self.my_level,
            level_name: (self.merchant_config.level_names[tm.my_level - self.my_level - 1] rescue nil)
          })
        end
        mc = tm.merchant_config
        mc = tm.create_merchant_config(config) unless mc
        mc.update(config)
      end
    end

    def sub_basic_info
      info = {
        _id: _id,
        _type: _type,
        license_type: self.try(:license_type),
        level_code: level_code,
        parent_id: parent_id,
        partner_mch_id: self.try(:partner_mch_id),
        platform_merchant_id: self.try(:platform_merchant_id),
        status: status,
        business_type: self[:business_type],
        created_at: created_at.to_f, # 返回毫秒级，方便分页
        updated_at: updated_at.to_f, # 返回毫秒级，方便分页
      }
      info[:business] = self[:business]&.slice('short_name')
      info[:owner] = self[:owner]&.slice('name', 'mobile')
      info[:corporate] = self[:corporate]&.slice('full_name', 'license_num')
      info
    end

    def status_valid?
      status == 0
    end

    def balance account_type = nil
      if account_type
        BalanceAccount.where(merchant_id: self.id, account_type: account_type).first.balance
      else
        BalanceAccount.where(merchant_id: self.id).map(&:balance).inject(&:+)
      end
    rescue
      0
    end
  end

  class CommMerchant < Merchant
    # updatable_only_blank *%w[partner_id parent_id]
    # attr_readonly *%w[account_system]
    field :status, type: Integer, default: 1
    field :disabled_at, type: Time, default: ->{ Time.current }
  end

  class PlatformMerchant < Merchant
    # updatable_only_blank *%w[partner_id parent_id]
    # attr_readonly *%w[account_system]
    # has_many :sub_merchants
    # has_many :client_fee_rates
    field :status, type: Integer, default: 1
    field :disabled_at, type: Time, default: ->{ Time.current }
    field :desc_shared, type: Boolean
    field :arrears, type: Boolean, default: true
    # field :tenant_settle_rate, type: Integer
    field :cmbc_config, type: Hash #{ecp_merchant_num:, ecp_private_key:, ecp_password:, ecp_account_number:}

    has_many :tenant_merchants

    def private_key_fn
      PKEY_FILE % self.id
    end

    def key_pass
      cmbc_config[:ecp_password]
    end

    def zxzb_key_pass
      zxzb_config[:ecp_password]
    end

    def ddsyt_key_pass
      ddsyt_config[:ecp_password]
    end

    def skt_key_pass
      skt_config[:ecp_password]
    end

    def ryb_pri_path
      DIRECT_SM2_FILE % self.id
    end

    def ryb_client_jks
      DIRECT_CLIENT_JKS_FILE % self.id
    end

    def ryb_trust_jks
      DIRECT_TRUST_JKS_FILE % self.id
    end
  end

  class TenantMerchant < Merchant
    field :arrears, type: Boolean, default: false
    # updatable_only_blank *%w[parent_id]
    # attr_readonly *%w[partner_mch_id]
    # has_many :client_fee_rates
    # belongs_to :platform_merchant, index: true
    belongs_to :platform_merchant, index: true

    def platform_merchant?
      false
    end

    def cmbc_data
      t = self.owner
      comm = {
        clientId: self.id,
        actorName: t[:name],
        actorIdCode: t[:idcard_num],
        mobile: t[:mobile],
        # bankAcc: self.id,
        # bankNo: '',
        # openBranchNo: ''
      }

      data = if self.license_type.to_i == 3
               {
                 clientType: 0,
                 idType:     0,
                 clientName: t[:name],
                 idCode:     (t[:idcard_num].presence || '9999'),
               }
             else
               {
                 clientType: 1,
                 idType:     1,
                 clientName: self.dig(:corporate, :full_name),
                 idCode:     (self.dig(:corporate, :license_num).presence || '9999'),
               }
             end
      comm + data
    end

    def zxzb_data
      {
        vacctBusiId: self.id,
        vacctBusiName: self.dig(:business, :short_name),
      }
    end
  end

  class GroupMerchant < Merchant; end
  class PooulMerchant < Merchant; end
  class PartnerMerchant < Merchant; end
  class CustMerchant < Merchant; end

  class DirectBank
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:CmbcDirect) }

    belongs_to :merchant

    class DirectBefore < self
    end
    class DirectInfo < self
    end
  end

  class MerchantConfig
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    as_json_filter without: %i[mini_secret zt_platmerid zt_platpfx zt_platpwd zt_bill_user zt_bill_pwd]

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:MerchantConfig) }
    # 基本配置
    field :level, type: Integer # 入驻使用 1: 一级, 2: 二级, 3: 三级
    field :level_names, type: Array # 平台使用 [大区, 办事处, 经销商]
    field :level_name, type: String # 入驻使用 具体几级对应到平台的 level_names
    field :logo, type: String
    field :desc, type: Integer
    field :template_id, type: Integer
    field :notify_url, type: String
    # 实名认证
    field :need_identify, type: Boolean, default: false # 是否需要实名
    field :allow_users, type: Array, default: [] # 允许支付的一些人的实名信息
    # 为超需要再attach中必填手机号
    field :must_attach, type: Boolean, default: false # 支付时附加信息是否必填
    # 分账客户的特殊配置，抓钱
    # field :separate_account, type: Boolean, default: false # 是否是分账客户，配置在平台，为true则旗下入驻有以下跟随配置
    field :auth_deduct, type: Boolean, default: false # 是否需要授权收款功能（抓钱）
    field :auth_deduct_target, type: String # 授权收款对应的商户id，从该商户绑定的民生银行帐号进行收款，merchant_id可以为平台商户/普通商户
    field :auto_charge, type: Boolean, default: false # 是否需要自动收取平台手续费及分账，包括授权收款和内部转账
    # field :deduct_rate, type: Integer # 从授权收款对应的商户那里抓取金额的比例，万分之，配置在入驻商户
    # field :agent_rate, type: Integer # 分给代理商的比例，万分之，配置在入驻商户
    # 更新父级商户需要的配置字段
    # field :allow_update_parent, type: Boolean, default: false # 平台使用，是否可以更新下级的父级
    # field :history_data, type: Boolean, default: false # 平台使用，是否查看更换父级后的历史数据

    belongs_to :merchant, index: true

    def tenant_info
      {
        level:         self.level,
        level_name:    self.level_name,
        logo:          self.logo,
        desc:          self.desc,
        template_id:   self.template_id,
        notify_url:    self.notify_url,
        allow_users:   self.allow_users,
        need_identify: self.need_identify
      }
    end
  end

  # class CmbcConfig
  #   include Mongoid::MyDbTools include Mongoid::Timestamps
  #   field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }
  #
  #   belongs_to :merchant, index: true
  # end
  #
  # class Balance
  #   include Mongoid::MyDbTools include Mongoid::Timestamps
  #   field :_id, type: String, default: ->{ AutoIncId.get_next_by_date(self.class.name) }
  #   # updatable_only_blank *%w[cmbc_virtual_num]
  #
  #   field :balance_type, type: Integer, default: 0
  #   field :up_account_no, type: String, default: ''
  #   field :amount, type: Integer, default: 0
  #   field :amount_available, type: Integer, default: 0
  #   field :amount_in_transit, type: Integer, default: 0
  #   field :amount_block, type: Integer, default: 0
  #   field :receivable, type: Integer, default: 0
  #   field :accounts_payable, type: Integer, default: 0
  #   field :auto_withdraw, type: Boolean, default: false
  #   field :limit_btm_withdraw, type: Integer, default: 0
  #   field :limit_top_withdraw, type: Integer, default: 9999999999
  #   field :status, type: Boolean, default: true
  #
  #   belongs_to :merchant, index: true
  #
  # end


end


__END__
{
    "partner_id": #为空则可修改，非空不可修改
    "parent_id": #为空则可修改，非空不可修改
    "public_key": #可修改
    "share_key": #可修改
    "status": #可修改
    "is_platform": #普通商户可修改为平台商户，平台商户不可修改为普通商户
    "account_system": #不可修改
    "cmbc_config":{
        "is_bank_corporate": #可修改
        "is_virtual": #可修改
        "acnt_no": "", #可修改
        "act_name": "", #可修改
        "base_url": "", #可修改
        "channel_name": "", #可修改
        "client_id": "", #可修改
        "company_short_name": "", #可修改
        "user_id": "", #可修改
        "user_pswd": "" #可修改
    }
    "share_certificate": #可修改
}
