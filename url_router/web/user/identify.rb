# frozen_string_literal: true

module Ns
  class Url_Web_User_Identify < AppBase

    # 限制付款人微信认证
    apost '/wechat' do
      login_required!

      m = Merchant.find(@t[:merchant_id])
      # mc = MerchantConfig.find_by(merchant_id: @t[:merchant_id])
      # allow_user = {}
      # allow_users = mc.allow_users.map do |u|
      #   if u[:real_name] == @t[:real_name] && !(curr_uid.in?(u[:user_ids].to_a))
      #     allow_user = u.clone
      #     u[:user_ids] = u[:user_ids].to_a + [curr_uid]
      #   end
      #   u
      # end
      allow_user = AuthUser.where(merchant_id: @t[:merchant_id], real_name: @t[:real_name], audit_status: nil).first
      if @t[:amount] != 100 && @t[:amount] != 500
        halt_err :amount_err
      elsif allow_user.blank?
        halt_err :allow_user_empty
      elsif curr_user.wechat_identify && curr_uid.in?(allow_user[:user_ids].to_a)
        halt_err :already_identify
      else
        # 强制把amount改为0.3
        @t[:amount] = 30
        log = IdentifyLog::Wechat.create!(@t.merge(m.basic_info).merge(user_id: curr_uid, platform_merchant_id: m.platform_merchant_id))
        company_payment(@t.merge(partner_trade_no: log.id))
        callback do |http|
          s = http.response.auto_parsed!
          if s[:return_code]['SUCCESS'] && s[:result_code]['SUCCESS']
            # 认证通过后，需要做一些操作
            # 更新商户配置中的allow_users，把user_id加进去，user_id是个数组
            # 更新当前用户认证字段为通过，并且把商户配置中收集的信息更新到curr_user
            # 为curr_user和传过来的merchant_id创建一个绑定
            # 为identify_log更新状态信息

            # mc.update(allow_users: allow_users)
            allow_user.update(status: true, user_ids: (allow_user.user_ids.to_a << curr_uid))
            MerchantUserBinding.find_or_create_by(merchant_id: @t[:merchant_id], user_id: curr_uid)
            curr_user.update(curr_merchant_id: @t[:merchant_id], wechat_identify: true, real_name: allow_user[:real_name], idcard_num: allow_user[:idcard_num])
            log.update(status: true, remark: '认证成功', out_identify_id: s[:payment_no], updated_at: s[:payment_time])

            halt_ok
          elsif s[:err_code]['AMOUNT_LIMIT']
            log.update(remark: '金额超限')
            halt_err code: 999999, msg: '金额超限'
          else
            log.update(remark: s[:err_code_des])
            halt_err :identify_err, msg: s[:err_code_des]
          end
        end

        errback do |debug_doc|
          log.update(remark: '微信访问出错', debug: debug_doc)
          halt_err :wechat_fail, debug: debug_doc
        end
      end
    end

    # 20190731 弃用
    # 限制付款人阿里的芝麻认证
    apost '/alipay' do
      login_required!

      m = Merchant.find(@t[:merchant_id])
      mc = MerchantConfig.find_by(merchant_id: @t[:merchant_id])
      allow_user = {}
      allow_users = mc.allow_users.map do |u|
        if u[:real_name] == @t[:real_name] && !(@t[:user_id].in?(u[:user_ids].to_a))
          allow_user = u.clone
          u[:user_ids] = u[:user_ids].to_a + [@t[:user_id]]
        end
        u
      end
      if allow_user.empty?
        halt_err :allow_user_empty
      elsif curr_user.alipay_identify && curr_uid.in?(allow_user[:user_ids].to_a)
        halt_err :already_identify
      else
        log = IdentifyLog::Alipay.create!(@t.merge(m.basic_info).merge(user_id: curr_uid, platform_merchant_id: m.platform_merchant_id))
        zhima_certify_init(@t.merge(transaction_id: log.id))
        callback do |http|
          doc = Json(http.response)
          sign_result, r = AlipaySignTools.verify(doc)
          if sign_result
            if r[:code] == '10000'
              log.update(out_identify_id: r[:biz_no])
              halt_ok data: zhima_certify_url(r[:biz_no], m.id, :allow_user)
            else
              halt_err msg: r[:sub_msg]
            end
          else
            halt_err :verify_sign_err
          end
        end

        errback do |debug_doc|
          halt_err :alipay_fail, debug: debug_doc
        end
      end
    end

    # 20190731 弃用
    # 限制付款人阿里的芝麻认证结果查询
    apost '/alipay_query' do
      mc = MerchantConfig.find_by(merchant_id: @t[:merchant_id])
      uid = @t[:user_id].to_i
      
      zhima_certify_query(@t[:biz_no])
      callback do |http|
        doc = Json(http.response)
        sign_result, r = AlipaySignTools.verify(doc)
        if sign_result
          if r[:code] == '10000'
            log = IdentifyLog.find_by(out_identify_id: @t[:biz_no])
            if r[:passed] == 'true'
              # 认证成功要进行许多操作
              allow_user = {}
              allow_users = mc.allow_users.map do |u|
                if u[:real_name] == log.real_name && !(uid.in?(u[:user_ids].to_a))
                  allow_user = u.clone
                  u[:user_ids] = u[:user_ids].to_a + [uid]
                end
                u
              end
              if allow_user.empty?
                log.update(remark: 'allow_user_empty')
                halt_err :allow_user_empty
              else
                mc.update(allow_users: allow_users)
                MerchantUserBinding.find_or_create_by(merchant_id: mc.merchant_id, user_id: uid)
                User.find(uid).update(curr_merchant_id: @t[:merchant_id], alipay_identify: true, real_name: allow_user[:real_name], idcard_num: allow_user[:idcard_num])
                log.update(status: true, remark: '认证成功')

                halt_ok
              end
            else
              log.update(remark: r[:failed_reason])
              halt_err msg: r[:failed_reason]
            end
          else
            halt_err msg: r[:sub_msg]
          end
        else
          halt_err :verify_sign_err
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

    # 限制付款人阿里身份验证
    apost '/alipay_certify' do
      login_required!

      m = Merchant.find(@t[:merchant_id])
      # mc = MerchantConfig.find_by(merchant_id: @t[:merchant_id])
      # allow_user = {}
      # allow_users = mc.allow_users.map do |u|
      #   if u[:real_name] == @t[:real_name] && !(@t[:user_id].in?(u[:user_ids].to_a))
      #     allow_user = u.clone
      #     u[:user_ids] = u[:user_ids].to_a + [@t[:user_id]]
      #   end
      #   u
      # end
      allow_user = AuthUser.where(merchant_id: @t[:merchant_id], real_name: @t[:real_name], audit_status: nil).first
      if allow_user.blank?
        halt_err :allow_user_empty
      elsif curr_user.alipay_identify && curr_uid.in?(allow_user[:user_ids].to_a)
        halt_err :already_identify
      else
        log = IdentifyLog::Alipay.create!(@t.merge(m.basic_info).merge(user_id: curr_uid, platform_merchant_id: m.platform_merchant_id))
        ali_certify_init(@t.merge(outer_order_no: log.id), m.id, :allow_user)
        callback do |http|
          doc = Json(http.response)
          sign_result, r = AlipaySignTools.verify(doc)
          if sign_result
            if r[:code] == '10000'
              log.update(out_identify_id: r[:certify_id])
              halt_ok data: ali_certify_url(r[:certify_id])
            else
              halt_err msg: r[:sub_msg]
            end
          else
            halt_err :verify_sign_err
          end
        end

        errback do |debug_doc|
          halt_err :alipay_fail, debug: debug_doc
        end
      end
    end

    # 限制付款人阿里身份验证结果查询
    apost '/alipay_certify_query' do
      # mc = MerchantConfig.find_by(merchant_id: @t[:merchant_id])
      uid = @t[:user_id].to_i

      log = IdentifyLog.find(@t[:outer_order_no])
      ali_certify_query(log[:out_identify_id])
      callback do |http|
        doc = Json(http.response)
        sign_result, r = AlipaySignTools.verify(doc)
        if sign_result
          if r[:code] == '10000'
            if r[:passed] == 'T'
              # 认证成功要进行许多操作
              # allow_user = {}
              # allow_users = mc.allow_users.map do |u|
              #   if u[:real_name] == log.real_name && !(uid.in?(u[:user_ids].to_a))
              #     allow_user = u.clone
              #     u[:user_ids] = u[:user_ids].to_a + [uid]
              #   end
              #   u
              # end
              allow_user = AuthUser.where(merchant_id: @t[:merchant_id], real_name: log[:real_name], audit_status: nil).first
              if allow_user.blank?
                log.update(remark: 'allow_user_empty')
                halt_err :allow_user_empty
              else
                # mc.update(allow_users: allow_users)
                allow_user.update(status: true, user_ids: (allow_user.user_ids.to_a << uid))
                MerchantUserBinding.find_or_create_by(merchant_id: allow_user.merchant_id, user_id: uid)
                User.find(uid).update(curr_merchant_id: @t[:merchant_id], alipay_identify: true, real_name: allow_user[:real_name], idcard_num: allow_user[:idcard_num])
                log.update(status: true, remark: '认证成功')
                data = { buyer_id: SnsAccount::Alipay.where(user_id: uid).first&.openid }

                halt_ok data: data
              end
            else
              log.update(remark: '认证失败')
              halt_err msg: '认证失败'
            end
          else
            halt_err msg: r[:sub_msg]
          end
        else
          halt_err :verify_sign_err
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

    get '/clear_test' do
      User.find(302).update(wechat_identify: false)
      User.find(4065).update(alipay_identify: false)

      halt_ok
    end

    # 用户通用的微信认证
    apost '/user_wechat' do
      login_required!

      m = PooulMerchant.first # 认证log要挂在它旗下
      if @t[:amount] != 100 && @t[:amount] != 500
        halt_err :amount_err
      elsif curr_user.wechat_identify
        halt_err :already_identify
      else
        # 强制把amount改为0.3
        @t[:amount] = 30
        log = IdentifyLog::Wechat.create!(@t.merge(m.basic_info).merge(user_id: curr_uid))
        company_payment(@t.merge(partner_trade_no: log.id))
        callback do |http|
          s = http.response.auto_parsed!
          if s[:return_code]['SUCCESS'] && s[:result_code]['SUCCESS']
            curr_user.update(wechat_identify: true, real_name: @t[:real_name], idcard_num: @t[:idcard_num])
            log.update(status: true, remark: '认证成功', out_identify_id: s[:payment_no], updated_at: s[:payment_time])
            halt_ok
          elsif s[:err_code]['AMOUNT_LIMIT']
            log.update(remark: '金额超限')
            halt_err code: 999999, msg: '金额超限'
          else
            log.update(remark: s[:err_code_des])
            halt_err :identify_err, msg: s[:err_code_des]
          end
        end

        errback do |debug_doc|
          log.update(remark: '微信访问出错', debug: debug_doc)
          halt_err :wechat_fail, debug: debug_doc
        end
      end
    end

    # 20190731 弃用
    # 用户通用的阿里的芝麻认证
    apost '/user_alipay' do
      login_required!

      m = PooulMerchant.first # 认证log要挂在它旗下
      if curr_user.alipay_identify
        halt_err :already_identify
      else
        log = IdentifyLog::Alipay.create!(@t.merge(m.basic_info).merge(user_id: curr_uid))
        zhima_certify_init(@t.merge(transaction_id: log.id))
        callback do |http|
          doc = Json(http.response)
          sign_result, r = AlipaySignTools.verify(doc)
          if sign_result
            if r[:code] == '10000'
              log.update(out_identify_id: r[:biz_no])
              halt_ok data: zhima_certify_url(r[:biz_no], nil, :user_common)
            else
              halt_err msg: r[:sub_msg]
            end
          else
            halt_err :verify_sign_err
          end
        end

        errback do |debug_doc|
          halt_err :alipay_fail, debug: debug_doc
        end
      end
    end

    # 20190731 弃用
    # 用户通用的阿里的芝麻认证结果查询
    apost '/user_alipay_query' do
      uid = @t[:user_id].to_i
      
      zhima_certify_query(@t[:biz_no])
      callback do |http|
        doc = Json(http.response)
        sign_result, r = AlipaySignTools.verify(doc)
        if sign_result
          if r[:code] == '10000'
            log = IdentifyLog.find_by(out_identify_id: @t[:biz_no])
            if r[:passed] == 'true'
              User.find(uid).update(alipay_identify: true, real_name: log[:real_name], idcard_num: log[:idcard_num])
              log.update(status: true, remark: '认证成功')
              halt_ok
            else
              log.update(remark: r[:failed_reason])
              halt_err msg: r[:failed_reason]
            end
          else
            halt_err msg: r[:sub_msg]
          end
        else
          halt_err :verify_sign_err
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

    # 用户通用阿里身份验证初始化
    apost '/common_alipay_verify' do
      login_required!

      m = PooulMerchant.first # 认证log要挂在它旗下
      if curr_user.alipay_identify
        halt_err :already_identify
      else
        log = IdentifyLog::Alipay.create!(@t.merge(m.basic_info).merge(user_id: curr_uid))
        ali_certify_init(@t.merge(outer_order_no: log.id), nil, :user_common)
        callback do |http|
          doc = Json(http.response)
          sign_result, r = AlipaySignTools.verify(doc)
          if sign_result
            if r[:code] == '10000'
              log.update(out_identify_id: r[:certify_id])
              halt_ok data: ali_certify_url(r[:certify_id])
            else
              halt_err msg: r[:sub_msg]
            end
          else
            halt_err :verify_sign_err
          end
        end

        errback do |debug_doc|
          halt_err :alipay_fail, debug: debug_doc
        end
      end
    end

    # 用户通用阿里身份验证查询
    apost '/common_alipay_query' do
      uid = @t[:user_id].to_i
      
      log = IdentifyLog.find(@t[:outer_order_no])
      ali_certify_query(log[:out_identify_id])
      callback do |http|
        doc = Json(http.response)
        sign_result, r = AlipaySignTools.verify(doc)
        # puts r
        if sign_result
          if r[:code] == '10000'
            if r[:passed] == 'T'
              User.find(uid).update(alipay_identify: true, real_name: log[:real_name], idcard_num: log[:idcard_num])
              log.update(status: true, remark: '认证成功')
              halt_ok
            else
              log.update(remark: '认证失败')
              halt_err msg: '认证失败'
            end
          else
            halt_err msg: r[:sub_msg]
          end
        else
          halt_err :verify_sign_err
        end
      end

      errback do |debug_doc|
        halt_err :alipay_fail, debug: debug_doc
      end
    end

  end
end
