# frozen_string_literal: true

module Ns
  class PayRoute
    class Ztfzout < self

      # 中投分账通道，用客户自己的一级商户号的情况

      def basic_info
        {
          _id: _id,
          platmerid: zt_platmerid, # 平台商户号，固定
          settle_rate: settle_rate, # 客户签约费率
          channel_mch_id: channel_mch_id, # 渠道商户号
          is_out_fee: self[:is_out_fee], # 是否外收
          prifit_merid: self[:prifit_merid], # 是外收则一定是0费率，而给客户展示不能为0，中间差额部分由普尔先收
        }
      end

      def sign! doc
        doc[:message].merge!(sign: sign(doc[:message][:data]))
        # 格式固定如下
        {
          formatType: 'json',
          cryptType: 'cert',
          signType: 'cert',
          data: encrypt(doc)
        }
      end

      def sign doc
        str = doc.to_json
        data = {
          str: str,
          id: zt_platpfx_id,
          pwd: zt_platpwd
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/sign', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      def encrypt doc
        data = {
          str: doc.to_json
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/encrypt', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      def decrypt str
        data = {
          str: str,
          id: zt_platpfx_id,
          pwd: zt_platpwd
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/decrypt', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      def verify doc, sgntr
        str = doc.to_json unless doc.is_a? String
        data = {
          str: str,
          sign: sgntr
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/verify', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      # 中投分账外部支付路由，查询收益商户的余额
      def profit_balance
        url = 'https://www.umbpay.cn/cashier/trans/service.do'
        platmerid = PayRoute::Ztfz::PLATMERID
        mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
        platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
        head = {
          platmerid: platmerid,
          tranflow: platmerid + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
          trancode: 'CAS011',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S')
        }
        body = {
          merid: self[:prifit_merid],
        }
        d = { body: body, head: head }
        data = { message: { data: { body: body, head: head }, sign: sign(d) } }
        doc = {
          formatType: 'json',
          cryptType: 'cert',
          signType: 'cert',
          data: encrypt(data)
        }
        response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        resp = decrypt(response.body)
        r = Json(resp)
        if verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
          r[:message][:data][:body]
        else
          Debug.log(title: 'ztfz_query_balance_verify_err', body: r)
          app_raise :ztfz_query_balance_verify_err
        end
      end

      # 中投分账外部支付路由，收益商户的提现
      def profit_withdraw fee
        url = 'https://www.umbpay.cn/cashier/trans/service.do'
        platmerid = PayRoute::Ztfz::PLATMERID
        mc = (merchant.tenant_merchant? ? merchant.platform_merchant : merchant).merchant_config
        platmerid = mc[:zt_platmerid] if mc[:zt_platmerid].present?
        self_withdraw_id = platmerid + SecureRandom.hex(8)
        head = {
          platmerid: platmerid,
          tranflow: self_withdraw_id,
          trancode: 'CAS010',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S')
        }
        body = {
          merid: self[:prifit_merid],
          amount: fee.to_yuan,
          remark: '收益提现',
        }
        d = { body: body, head: head }
        data = { message: { data: { body: body, head: head }, sign: sign(d) } }
        doc = {
          formatType: 'json',
          cryptType: 'cert',
          signType: 'cert',
          data: encrypt(data)
        }
        response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        resp = decrypt(response.body)
        r = Json(resp)
        if verify(resp[resp.index('{"head":')...resp.index(',"sign":')], r[:message][:sign])
          if r[:message][:data][:head][:respcode].in?(['C000000000', 'W000000000'])
            { ret: true, self_withdraw_id: self_withdraw_id }
          else
            Debug.log(title: 'profit_withdraw_fail', resp: r)
            { ret: false, self_withdraw_id: self_withdraw_id, resp: r }
          end
        else
          Debug.log(title: 'profit_withdraw_verify_fail', resp: r)
          { ret: false, self_withdraw_id: self_withdraw_id, resp: r }
        end
      end

    end
  end
end
