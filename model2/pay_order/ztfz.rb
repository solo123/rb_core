# frozen_string_literal: true

module Ns
  class PayOrder
    class Ztfz < self
      # 中投科信
      field :attach, type: String
      field :spbill_create_ip, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      def notify_ack
        'SUCC'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.scan
        wechat.micro
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
        alipay.jsapi
        quickpay.credit
        quickpay.deposit
        gateway.b2b
        gateway.b2cdeposit
        web.transfer
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      PayTypes = {
        'wechat.scan'     => '04',
        'wechat.micro'    => '08',
        'wechat.jsapi'    => '05',
        'wechat.jsminipg' => '05',
        'alipay.scan'     => '06',
        'alipay.micro'    => '09',
        'alipay.jsapi'    => '07',
      }

      # 主地址
      TargetUrl = 'https://www.umbpay.cn/cashier/trans/service.do'

      # 请求上游
      def _forward_for(m, opts)
        if (gateway_pay? || web_transfer?) && m == :pay
          data = { pay_url: TargetUrl, pay_info: transform_signed_for(m, opts) }
          update!(trade_state: 6) # 更新为支付中
          return { code: 0, msg: 'success', data: data }.compact
        end
        return { code: 600, msg: :not_allow_refund } if quickpay? && m.to_s['refund'].present?
        # AsyncHttp.form_post(TargetUrl, body: transform_signed_for(m, opts)).notify(self)
        # comm_callback(m, opts)
        response = HTTParty.post(TargetUrl, body: transform_signed_for(m, opts), headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        doc = {
          resp_body:       response.body,
          pay_route_id:    self[:pay_route_id],
          refund_order_id: opts[:refund_order]&.id
        }.compact
        d = responses.create!(doc, Response::Constget(short_class_name).Constget(m))
        http_feed_back(d)
      rescue Mongo::Error::OperationFailure => e
        if e.message =~ /^E11000 duplicate key.+"(\w+)"/
          d = Response.find_by(sign: $1)
          http_feed_back(d)
        else
          raise
        end
      end

      def doc_for_quickpay_token(opts)
        pr_info = pay_route.basic_info
        self_token_id = pr_info[:platmerid] + SecureRandom.hex(10)
        self.update(self_token_id: self_token_id)
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: self_token_id,
          trancode: 'CAS003',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          # ztpage: '', # 是否跳转页面
        }
        body_data = {
          merid: pr_info[:channel_mch_id],
          accountno: self[:account_num],
          accountname: self[:account_name],
          tranamt: self[:total_fee].to_yuan,
          certtype: '01',
          certno: self[:idcard_num],
          mobileno: self[:mobile],
          expireddate: opts[:expired_date],
          cvv2: opts[:cvv2],
        }.compact_blank
        { message: { data: { body: body_data, head: head } } }
      end

      def doc_for_pay(opts)
        return gateway_pay_body(opts) if gateway_pay?
        return web_transfer_body(opts) if web_transfer?
        pr_info = pay_route.basic_info
        self_trade_id = pr_info[:platmerid] + SecureRandom.hex(10)
        self.update(self_trade_id: self_trade_id)
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: self_trade_id,
          trancode: (quickpay? ? 'CAS002' : 'CAS016'),
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          # ztpage: '', # 是否跳转页面
        }
        pat_rate = pay_type == 'quickpay.credit' ? 42 : (pay_type == 'quickpay.deposit' ? 26 : pr_info[:patrate])
        patfee = calc_trade_fee(self[:total_fee], pat_rate) # 平台成本手续费
        # 分账参数
        profitlist = (quickpay? ? [{ merid: pr_info[:platmerid], proportion: (self[:trade_fee] - patfee).to_yuan }] : [{ merid: pr_info[:platmerid], profitamt: (self[:trade_fee] - patfee).to_yuan }])
        royalties = RoyaltyParam.royalty_msg(id)
        # merfee = settle_fee # 商户自己所得
        if royalties.present?
          royalties.each do |r|
            if r[:up_merid].present?
              profitlist << (quickpay? ? { merid: r[:up_merid], proportion: r[:royalty_fee].to_yuan } : { merid: r[:up_merid], profitamt: r[:royalty_fee].to_yuan })
              # merfee = merfee - r[:royalty_fee]
            end
          end
        else
          profitlist << (quickpay? ? { merid: pr_info[:channel_mch_id], proportion: self[:settle_fee].to_yuan } : { merid: pr_info[:channel_mch_id], profitamt: self[:settle_fee].to_yuan })
        end
        # profitlist << { merid: pr_info[:channel_mch_id], profitamt: merfee.to_yuan }
        body_data = quickpay? ? quickpay_body(pr_info, patfee, profitlist) : code_pay_body(pr_info, patfee, profitlist)
        { message: { data: { body: body_data, head: head } } }
      end

      def web_transfer_body opts
        pr_info = pay_route.basic_info
        self_trade_id = pr_info[:platmerid] + SecureRandom.hex(10)
        self.update(self_trade_id: self_trade_id)
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: self_trade_id,
          trancode: 'CAS046',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          ztpage: 'true', # 是否跳转页面
        }
        patfee = 1000 # 平台成本手续费，单笔底价10元
        # 分账参数
        profitamtList = [{ merid: pr_info[:platmerid], profitamt: (self[:trade_fee] - patfee).to_yuan }]
        royalties = RoyaltyParam.royalty_msg(id)
        if royalties.present?
          royalties.each do |r|
            if r[:up_merid].present?
              profitamtList << { merid: r[:up_merid], profitamt: r[:royalty_fee].to_yuan }
            end
          end
        else
          profitamtList << { merid: pr_info[:channel_mch_id], profitamt: self[:settle_fee].to_yuan }
        end
        body_data = {
          merid: pr_info[:channel_mch_id],
          tranamt: self[:total_fee].to_yuan,
          serverurl: Url_V2_Notifies.url_for(self),
          patfee: patfee.to_yuan, # 平台成本手续费
          profittype: '01', # 00 比例，01 固定金额
          profitlist: { profitamtList: profitamtList }.to_json,
          productlist: { productlist: [{ productname: body, productnum: '1', productamt: '1' }] }.to_json,
        }.compact_blank
        { message: { data: { body: body_data, head: head } } }
      end

      def gateway_pay_body opts
        pr_info = pay_route.basic_info
        self_trade_id = pr_info[:platmerid] + SecureRandom.hex(10)
        self.update(self_trade_id: self_trade_id)
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: self_trade_id,
          trancode: 'CAS001',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          ztpage: 'true', # 是否跳转页面
        }
        if pay_type == 'gateway.b2b'
          patfee = 800
        else
          patfee = calc_trade_fee(self[:total_fee], 15) # 平台成本手续费
        end
        # 分账参数
        profitlist = [{ merid: pr_info[:platmerid], proportion: (self[:trade_fee] - patfee).to_yuan }]
        royalties = RoyaltyParam.royalty_msg(id)
        # merfee = settle_fee # 商户自己所得
        if royalties.present?
          royalties.each do |r|
            if r[:up_merid].present?
              profitlist << { merid: r[:up_merid], proportion: r[:royalty_fee].to_yuan }
              # merfee = merfee - r[:royalty_fee]
            end
          end
        else
          profitlist << { merid: pr_info[:channel_mch_id], proportion: self[:settle_fee].to_yuan }
        end
        body_data = {
          merid: pr_info[:channel_mch_id],
          bankcode: self[:bank_code],
          cardtype: (self[:account_type] == '00' ? '01' : '99'),
          accounttype: self[:account_type],
          tranamt: self[:total_fee].to_yuan,
          ordertype: '0',
          patfee: patfee.to_yuan, # 平台成本手续费
          profittype: '01', # 00 比例，01 固定金额
          profitlist: { profitlist: profitlist }.to_json,
          weburl: self[:returl],
          serverurl: Url_V2_Notifies.url_for(self),
          productlist: { productlist: [{ productname: body, productnum: '1', productamt: '1' }] }.to_json,
        }.compact_blank
        { message: { data: { body: body_data, head: head } } }
      end

      def quickpay_body pr_info, patfee, profitlist
        {
          merid: pr_info[:channel_mch_id],
          accountno: self[:account_num],
          accountname: self[:account_name],
          tranamt: self[:total_fee].to_yuan,
          certtype: '01',
          certno: self[:idcard_num],
          mobileno: self[:mobile],
          merorderid: self[:mobile_order_id],
          custid: self[:custid],
          phonetoken: self[:mobile_token],
          phonevercode: self[:mobile_code],
          serverurl: Url_V2_Notifies.url_for(self),
          ordertype: '0',
          patfee: patfee.to_yuan, # 平台成本手续费
          profittype: '01', # 00 比例，01 固定金额
          profitlist: { profitlist: profitlist }.to_json,
          productlist: { productlist: [{ productname: body, productnum: '1', productamt: '1' }] }.to_json,
        }.compact_blank
      end

      def code_pay_body pr_info, patfee, profitlist
        body_data = {
          merid: pr_info[:channel_mch_id],
          paytype: PayTypes[pay_type], # 04：微信正扫 06：支付宝正扫 08：微信刷卡 09：支付宝刷卡 05：微信公众号
          tranamt: self[:total_fee].to_yuan,
          serverurl: Url_V2_Notifies.url_for(self),
          patfee: patfee.to_yuan, # 平台成本手续费
          profittype: '01', # 00 比例，01 固定金额
          profitlist: { profitamtList: profitlist }.to_json,
          productlist: { productlist: [{ productname: body, productnum: '1', productamt: '1' }] }.to_json,
          remark: attach, # 用于展示付款用途
          spbillcreateip: (spbill_create_ip.present? ? spbill_create_ip : '127.0.0.1'),
          deviceinfo: device_info,
        }.compact_blank
        if micro_pay?
          body_data.merge!({
            authcode: auth_code
          })
        end
        if jsapi_pay? || jsminipg_pay?
          body_data.merge!({
            subappid: sub_appid,
            openid: sub_openid
          })
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        if self.try(:openid)
          body_data.merge!({
            openid: openid,
            subappid: self.try(:appid) ? appid : (pay_type_wechat? ? 'wx26a0ffd6bfa99df7' : '2016101502183655')
          })
        end
        # 统一传buyer_id
        if self.try(:buyer_id)
          body_data.merge!({
            openid: buyer_id,
            subappid: self.try(:appid) ? appid : '2016101502183655'
          })
        end
        # 终端信息
        if pay_type_wechat? || pay_type_alipay?
          chltype = pay_type_wechat? ? 'WEIXIN' : 'ALI'
          term = TermReport.where(channel_mch_id: pr_info[:channel_mch_id], chltype: chltype).desc(:id).first
          if term.present?# && (self[:location].present? || self[:spbill_create_ip].present?)
            body_data[:terminalInfo] = {
              deviceId: (term.present? ? term.id_desc : nil),
              location: '+22.31/+114.02',
              # location: (self[:location].present? ? self[:location]: nil),
              # deviceIp: (self[:spbill_create_ip].present? ? self[:spbill_create_ip]: nil),
            }.to_json
          end
        end
        body_data
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: pr_info[:platmerid] + SecureRandom.hex(6),
          trancode: 'CAS008',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          # ztpage: '', # 是否跳转页面
        }
        body_data = {
          oritrancode: 'CAS016',
          oritranflow: self_trade_id
        }
        { message: { data: { body: body_data, head: head } } }
      end

      def doc_for_pay_close(opts)
        {}
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        {}
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        self_refund_id = pr_info[:platmerid] + SecureRandom.hex(10)
        # 此通道不支持部分退款，如有调用退款接口，强制更新refund_fee = total_fee
        # ro.update(self_refund_id: self_refund_id, refund_fee: total_fee)
        ro.update(self_refund_id: self_refund_id) # 20200304 add 支持部分退款
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: self_refund_id,
          trancode: 'CAS006',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          # ztpage: '', # 是否跳转页面
        }
        pat_rate = pay_type == 'quickpay.credit' ? 42 : (pay_type == 'quickpay.deposit' ? 26 : pr_info[:patrate])
        # patfee = calc_trade_fee(self[:total_fee], pat_rate) # 平台成本手续费
        # # 分账参数
        # refundlist = [{ merid: pr_info[:platmerid], refundamt: (trade_fee - patfee).to_yuan }]
        # royalties = RoyaltyParam.royalty_msg(id)
        # royalties.each do |r|
        #   refundlist << { merid: r[:up_merid], refundamt: r[:royalty_fee].to_yuan }
        # end if royalties.present?
        # 20200304 add 支持部分退款
        if ro[:refund_list].blank?
          # 退款时不传refundlist，还按照之前的来处理
          ro.update!(refund_fee: ((gateway_pay? || web_transfer?) ? self[:settle_fee] : self[:total_fee]))
          ro.reload
          patfee = calc_trade_fee(self[:total_fee], pat_rate) # 平台成本手续费
          # 分账参数
          refundlist = []
          if !gateway_pay? && !web_transfer? # 20220310 add 网关支付，转账支付，不退手续费
            refundlist = [{ merid: pr_info[:platmerid], refundamt: (trade_fee - patfee).to_yuan }]
          end
          royalties = RoyaltyParam.royalty_msg(id)
          if royalties.present?
            royalties.each do |r|
              refundlist << { merid: r[:up_merid], refundamt: r[:royalty_fee].to_yuan }
            end
          else
            refundlist << { merid: pr_info[:channel_mch_id], refundamt: self[:settle_fee].to_yuan }
          end
        else
          # 20201120 add 部分退款时，最后一笔退款的处理
          all_refund_fee = RefundOrder.where(pay_order_id: id, :refund_status.in => [0, 1]).sum(:refund_fee)
          if all_refund_fee + ro[:refund_fee] == total_fee
            # 等于就是最后一笔，这时候要用剩余手续费
            all_refund_ztfee = 0
            RefundOrder.where(pay_order_id: id, :refund_status.in => [0, 1]).each do |refund_order|
              all_refund_ztfee += ((calc_trade_fee(total_fee, pat_rate) * refund_order[:refund_fee]).to_d / total_fee).round(0).to_i
            end
            refund_ztfee = calc_trade_fee(total_fee, pat_rate) - all_refund_ztfee
          else
            # 小于的时候，要注意处理下多单退款时，总退款手续费，不能大于支付手续费
            refund_ztfee = ((calc_trade_fee(total_fee, pat_rate) * ro[:refund_fee]).to_d / total_fee).round(0).to_i
            all_refund_ztfee = 0
            RefundOrder.where(pay_order_id: id, :refund_status.in => [0, 1]).each do |refund_order|
              all_refund_ztfee += ((calc_trade_fee(total_fee, pat_rate) * refund_order[:refund_fee]).to_d / total_fee).round(0).to_i
            end
            if refund_ztfee > calc_trade_fee(total_fee, pat_rate) - all_refund_ztfee
              refund_ztfee = calc_trade_fee(total_fee, pat_rate) - all_refund_ztfee
            end
          end
          # 20200304 add 支持部分退款
          # refund_ztfee = ((calc_trade_fee(total_fee, pat_rate) * ro[:refund_fee]).to_d / total_fee).round(0).to_i # 中投应退手续费
          # 普尔应退手续费，不用按照客户费率下应退手续费减去中投应退手续费计算，除了中投退的部分，补上剩余应退款到refundlist
          refund_patfee = ro[:refund_fee] - refund_ztfee - ro[:refund_list].inject(0){ |sum, r| sum + r[:refund_fee] }
          # 开始组装refundlist
          if refund_patfee < 0 || gateway_pay? || web_transfer? # 20220310 add 网关支付，转账支付，不退手续费
            # 负数的情况，说明普尔不需要退钱，而中投还需要补手续费，一般是最后一笔，中投还需要补退手续费才会这样
            # 这时候应该将refundlist中的值减小，使其满足中投要求 -> 中投要求：退款金额必须等于退款明细中金额与手续费金额之和
            # 减少refundlist里面的是因为之前的部分退款普尔有先退手续费，那么最后一笔要能退成功，就必须减少refundlist里面的金额
            # 我们可以自己加一条记录，这样中投备付金余额因为之前普尔补过手续费，会变多，而记录就能抵消掉这个多出来的余额
            refundlist = []
          else
            refundlist = refund_patfee > 0 ? [{ merid: pr_info[:platmerid], refundamt: refund_patfee.to_yuan }] : []
          end
          mids = ro[:refund_list].map{ |r| r[:merchant_id] }
          wrs = WithdrawRoute.enabled.where(:merchant_id.in => mids , withdraw_type: 3).all
          # 确保是最后一笔并且普尔有补偿手续费
          reduce_refund_list_fee = (refund_patfee < 0 && all_refund_fee + ro[:refund_fee] == total_fee) ? true : false
          ro[:refund_list].each do |rl|
            wr = wrs.select{ |w| w[:merchant_id] == rl[:merchant_id] }.first
            if reduce_refund_list_fee && rl[:refund_fee] > (-1 * refund_patfee)
              refundlist << { merid: wr[:sub_mch_id], refundamt: (rl[:refund_fee] + refund_patfee).to_yuan }
              RefundFill.create!(merchant_id: merchant_id, fill_merchant_id: rl[:merchant_id], pay_order_id: id, refund_order_id: ro.id, fill_fee: (-1 * refund_patfee))
              reduce_refund_list_fee = false
            else
              refundlist << { merid: wr[:sub_mch_id], refundamt: rl[:refund_fee].to_yuan }
            end
          end
        end
        body_data = {
          merid: pr_info[:channel_mch_id],
          oritranflow: self_trade_id,
          refundamt: ro[:refund_fee].to_yuan,
          refundlist: { refundlist: refundlist },
          remark: (ro.refund_desc ? ro.refund_desc : '退款'),
          serverurl: 'https://md.pooul.com/v2_test/notify',
          issupportcash: 'Y',
        }
        { message: { data: { body: body_data, head: head } } }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        head = {
          platmerid: pr_info[:platmerid],
          tranflow: pr_info[:platmerid] + SecureRandom.hex(6),
          trancode: 'CAS008',
          mertrandate: Time.now.strftime('%Y%m%d'),
          mertrantime: Time.now.strftime('%H%M%S'),
          # ztpage: '', # 是否跳转页面
        }
        body_data = {
          oritrancode: 'CAS006',
          oritranflow: ro[:self_refund_id]
        }
        { message: { data: { body: body_data, head: head } } }
      end

    end
  end
end


