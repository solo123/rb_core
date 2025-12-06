# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class User
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled

    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:User) }

    field :login_name, type: Array, default: []
    field :mobile, type: String
    field :user_name, type: String
    field :email, type: String

    field :password, type: String
    field :salt, type: String#, default: ->{ SecureRandom.hex(2) }
    # field :status, type: Boolean 用户状态以disabled_at为准

    field :wechat_binded, type: Boolean#, default: false
    field :alipay_binded, type: Boolean#, default: false
    field :wechat_identify, type: Boolean#, default: false
    field :alipay_identify, type: Boolean#, default: false

    field :real_name, type: String
    field :nick_name, type: String
    field :avatar_url, type: String
    field :sex, type: Integer, default: 0 #1为男性，2为女性(微信标准)
    # field :curr_merchant_id, type: String

    field :lock, type: Integer, default: 0

    # field :privs, type: Array, default: []
    as_json_filter without: %w[password salt]

    validates_format_of :email, message: '邮箱格式不正确!', with: EmailRegexp, allow_nil: true  #, :on => :create
    validates_format_of :mobile, message: '手机号码非法!', with: PhoneRegexp, allow_nil: true
    validates_format_of :user_name, message: '用户名格式错误，必须是6位以上20位以下纯字母或字母+数字的组合', with: UserNameRegexp, allow_nil: true, if: :user_name_check

    index login_name: 1#, password: 1, _type: 1
    index_unique_sparse :mobile
    index_ci_unique_sparse :user_name, :email

    Tlist = [:mobile, :email, :password]
    belongs_to :curr_merchant, index: true, class_name: 'Ns::Merchant', inverse_of: nil
    has_one :tmp_token
    has_many :sns_accounts#, after_add: :fectch_user_info

    # def fectch_user_info(sns)
    #   sns.fectch_user_info
    # end

    before_create do |s|
      self[:change_pwd_tip] = true
    end

    before_save do |s|
      s[:login_name] = [mobile, user_name, email].compact_blank #review: optimize needed
    end

    def user_name_check
      user_name_changed? && self._type == 'Ns::User::CustomerUser'
    end

    def console_convert
      arr = User.all.to_a
      User.collection.drop
      # mgclient['users', collation: { locale: 'en_US', strength: 2 }].create
      arr.each { |d| User.create d.as_document }
    end

    # default_scope { where(status: true) }

    # --------- class methods
    class << self
      def auth_by_password(login_name:, password:)
        if u = where(login_name: login_name).first
          u.password == digest_md5(password.to_s + u.salt.to_s) ? u : nil
        end
      end

      def auth_by_jwt(str)
        token = JSON::JWT.decode(str, JS_APP[:jwt_share_key])
        login_as(token['u'], make_login_token: true)
      rescue
        nil
      end

      def login_as(user_id, make_token: false)
        find(user_id).tap { |u| u.down_token if make_token } rescue nil
      end

      def tk
        MyEnv.login_token
      end

      def from_login_token
        return nil if tk.nil?
        u = TmpToken.find(tk).ttl_touch.user
        u&.enabled? ? u : nil
      rescue
        nil
      end
    end  # end of class


    # --------- instance methods

    def binded_merchant_ids
      @js_merchant_ids ||= MerchantUserBinding.where(user_id: id).pluck(:merchant_id)
    end

    def binded_merchants
      Merchant.in(id: binded_merchant_ids)
    end

    def direct_binded?(merchant_or_id)
      binded_merchant_ids.include? merchant_or_id.to_param.to_i
    end

    def privs_of(merchant_or_id, fn = :all)
      return [] if merchant_or_id.nil?

      if fn == :all
        privs = _fetch_privs(merchant_or_id, :self_privs)
        # if privs.nil? && curr_merchant.ancestor_of?(merchant_or_id)
        #   privs = _fetch_privs(curr_merchant, :desc_privs)
        # end
        if curr_merchant.ancestor_of?(merchant_or_id)
          privs = privs + _fetch_privs(curr_merchant, :desc_privs)
        end
      else
        privs = _fetch_privs(merchant_or_id, fn)
      end
      privs.uniq
    end

    def _fetch_privs(merchant_or_id, fn = :self_privs)
      t = MerchantUserBinding.where(user_id: id, merchant_id: merchant_or_id.to_param.to_i).first
      privs = t&.send fn
      privs.to_a
    end

    def make_token
      self.create_tmp_token.id
    end

    def down_token
      update(lock: 0)
      MyEnv.login_token = make_token
      self
    end

    def logout
      self.tmp_token.delete
      MyEnv.clear_login_token
      true
    end

    def password=(pass)
      self[:salt] = SecureRandom.hex(2)
      self[:password] = digest_md5(pass.to_s + salt)
    end

    def basic_info
      self#.slice(*field_list(:user))
    end

    def bind_merchant(code)
      return nil unless code
      bc = BindingCode.where(_id: code).first
      return :binding_code_err unless bc
      # doc = bc.slice(:merchant_id, :self_privs, :desc_privs, :invitor_id, :real_name, :idcard_num).merge(user_id: id)
      # if doc[:real_name] && doc[:idcard_num]
      #   # 需要实名认证，则需要判断当前用户是否实名一致
      #   if (self.wechat_identify || self.alipay_identify) && doc[:real_name] == self[:real_name] && doc[:idcard_num] == self[:idcard_num]
      #     MerchantUserBinding.where(merchant_id: doc[:merchant_id], user_id: doc[:user_id]).first_update_or_create! doc.except(:real_name, :idcard_num)
      #     update curr_merchant_id: doc[:merchant_id]
      #   else
      #     return :not_identify
      #   end
      # else
      #   # 不用实名认证，直接绑定
      #   MerchantUserBinding.where(merchant_id: doc[:merchant_id], user_id: doc[:user_id]).first_update_or_create! doc.except(:real_name, :idcard_num)
      #   update curr_merchant_id: doc[:merchant_id]
      # end
      # 20190531 add 旧的绑定码直接绑定管理员
      mub = MerchantUserBinding.where(merchant_id: bc.merchant_id, user_id: id).first
      MerchantUserBinding.create(merchant_id: bc.merchant_id, user_id: id, is_admin: true) if mub.blank?
      update curr_merchant_id: bc.merchant_id
      nil
    # rescue
    #   self
    end

    def pooul?
      PooulSuperUser === self || PooulUser === self
    end

    def pooul_super?
      PooulSuperUser === self
    end

    def pos_user?
      PosUser === self
    end

    class PooulSuperUser < self
    end

    class PooulUser < self; end

    class CustomerUser < self; end

    class PosUser < self; end

    class VoiceUser < self; end

    class LoanUser < self; end

  end

end
