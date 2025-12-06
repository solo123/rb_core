#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module AppHelpers
    extend ActiveSupport::Concern

    def _detect_ua
      case env['HTTP_USER_AGENT']
        when /ios|iphone/i then 'ios'
        when /android|okhttp/i then 'android'
        when /macintosh/i then 'mac'
        when /windows/i then 'windows'
        when /micromessenger/i then 'wechat'
        when /curl.+linux/i then 'bgjob'
        else
          'n/a'
      end
    end

    def curr_user=(u)
      @js_app[:user] = u
      @js_app[:user_id] = u&.id
      self.curr_merchant = u&.curr_merchant
    end

    #check once in before-filter and reuse.
    def curr_user
      @js_app[:user]
    end

    def curr_uid
      @js_app[:user_id]
    end

    def curr_user_info
      if curr_user
        t = MerchantUserBinding.where(user_id: curr_uid, merchant_id: curr_mid).first
        {
            class: curr_user.class.name,
            user_id: curr_uid,
            curr_merchant_id: curr_merchant&.slice(:_id, :level_code),
            binded_privs: t&.slice(:self_privs, :desc_privs)
        }
      else
        'Guest(not logged-in)'
      end
    end

    def params_user
      User.find params[:user_id]
    end

    def poc_user
      params[:user_id].present? ? params_user : curr_user
    end

    def curr_merchant=(m)
      @js_app[:merchant] = m
      @js_app[:merchant_id] = m&.id
    end

    def curr_merchant
      @js_app[:merchant]
    end

    def curr_mid
      @js_app[:merchant_id]
    end

    def params_merchant
      qable = curr_user.pooul? ? Merchant : curr_merchant.descendants
      qable.find params[:merchant_id]
    rescue
      halt_err :merchant_id_or_current_merchant_no_found
    end

    def poc_merchant
      m = params[:merchant_id].present? && params[:merchant_id] != curr_mid ? params_merchant : curr_merchant
      m.nil? ? halt_err(:no_current_merchant) : m
    end

    # 20200616 add 验证所操作商户是否下级
    def check_is_internal mid
      return if curr_user.pooul?
      return if mid.blank? || mid.to_s == curr_mid
      curr_merchant.descendants.find mid
    rescue
      Debug.log(title: 'merchant_id_or_current_merchant_no_found', path: env['REQUEST_URI'], method: env['REQUEST_METHOD'], mid: mid, curr_mid: curr_mid)
      halt_err :merchant_id_or_current_merchant_no_found
    end

    def login_required!
       curr_user&.enabled? || halt_err('login_required')
    end

    def privs_required(merchant, priv_str, fn = :all)
      # 20190522 add 新的权限验证，旧的失效
      return true

      login_required!
      target, priv_name = priv_str.split('/').map { |e| e.underscore }
      code = Privilege.find_or_create_by(target: target, priv_name: priv_name).code
      return true if curr_user.pooul?  #拥有最高权限
      t = curr_user.privs_of(merchant, fn)
      unless (t & [Privilege::SUPER, code]).present?   #warn: 注意数字与串的区别
        return false
      end
      true
    end

    def privs_required!(merchant, priv_str, fn = :all)
      # login_required!
      # target, priv_name = priv_str.split('/').map { |e| e.underscore }
      # code = Privilege.find_or_create_by(target: target, priv_name: priv_name).code
      # return if curr_user.pooul?  #拥有最高权限
      # t = curr_user.privs_of(merchant, fn)
      # unless (t & [Privilege::SUPER, code]).present?   #warn: 注意数字与串的区别
      #   # pname = target + '/' + priv_name
      #   # halt_err "privs require: (#{pname}:#{code}:#{fn})"
      #   halt_err "privs require: #{ priv_str }"
      # end
      halt_err "privs require: #{ priv_str }" unless privs_required(merchant, priv_str, fn)
    end

    def has_all_privs?(merchant, fn = :all)
      login_required!
      return true if curr_user.pooul?  #拥有最高权限
      t = curr_user.privs_of(merchant, fn)
      unless (t & [Privilege::SUPER]).present?   #warn: 注意数字与串的区别
        return false
      end
      true
    end

    def has_all_privs!(merchant, fn = :all)
      halt_err :has_not_all_privs unless has_all_privs?(merchant, fn)
    end

    def pooul_user_only!
      login_required!
      halt_err('pooul_user_only!') unless curr_user.pooul?
    end

    def pooul_superuser_only!
      login_required!
      halt_err('pooul_user_only!') unless curr_user.pooul_super?
    end

    def platform_merchants_only!
      login_required!
      app_raise('platform_merchants_only!') unless PlatformMerchant === curr_merchant #login_required
    end

    def check_unbind_permission!
      curr_user.user_name? || curr_user.login_name.size + (curr_user.wechat_binded ? 1 : 0) > 1 ||  halt_err(:last_binding_prohibited)
    end

    def email_code_verify!(u = nil)
      @t ||= {}
      u.nil? || @t.merge!(email: u.email)
      halt_err :verify_code_err unless Job::PonyEmail.verify_ok?(@t.slice(:email, :verify_code, :verify_type))
    end

    def mobile_code_verify!(u = nil)
      @t ||= {}
      u.nil? || @t.merge!(mobile: u.mobile)
      unless Job::AliSms.verify_ok?(@t.slice(:mobile, :verify_code, :verify_type))
        u = User::CustomerUser.where(mobile: @t[:mobile]).first
        if u.present?
          u.inc(lock: 1)
          # code_key = 'verify_code_err_' + u.lock.to_s
          # halt_err code_key
        end
        halt_err :verify_code_err
      end
    end

    def password_verify_fail?
      @t ||= {}
      curr_user.password? && curr_user.password != digest_md5(@t[:password].to_s + curr_user.salt.to_s)
    end

    def params_time_range
      ta = params[:time_start] && Time.at(params[:time_start].to_i) || Date.current.to_time
      tb = params[:time_end] && Time.at(params[:time_end].to_i) || Time.current
      ta..tb
    end

    def check_blank? *args
      args.each do |a|
        return false if a.blank?
      end
      return true
    end

  end
end

