# frozen_string_literal: true

module Ns
  class PayOrder
    class Zt < self
      # 中投科信
      field :attach, type: String
      field :spbill_create_ip, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      def notify_ack
        'SUCC'
      end

      # 云闪付底价费率
      # 储蓄卡 <= 1000 1.9%, > 1000 4.2%, 18封顶
      # 信用卡 <= 1000 2.9%, > 1000 5.5%

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        cashier.init
        wechat.scan
        wechat.micro
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
        alipay.jsapi
        unionpay.scan
        unionpay.micro
        quickpay.deposit
        quickpay.credit
        gateway.b2b
        gateway.b2cdeposit
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      AgentIds = {
        'wechat.scan'     => 'API_WXQRCODE',
        'wechat.micro'    => 'API_WXSCAN',
        'wechat.jsapi'    => 'H5_WXJSAPI',
        'wechat.jsminipg' => 'H5_WXJSAPI',
        'alipay.scan'     => 'API_ZFBQRCODE',
        'alipay.micro'    => 'API_ZFBSCAN',
        'alipay.jsapi'    => 'H5_ZFBJSAPI',
        'unionpay.scan'   => 'API_UPQRCODE',
        'unionpay.micro'  => 'API_UPSCAN',
      }

      # 主地址
      TargetUrl = 'https://www.umbpay.com/qrpay/apitrans/service.do'
      QuickUrl = 'https://www.umbpay.com/QuickPay/trans/service.do'
      GatewayUrl = 'https://www.umbpay.com/pay2_1_/trans/netpayService.do'

      # 请求上游
      def _forward_for(m, opts)
        # AsyncHttp.form_post(TargetUrl, body: transform_signed_for(m, opts)).notify(self)
        # comm_callback(m, opts)
        if gateway_pay? && m == :pay
          data = { pay_url: GatewayUrl, pay_info: transform_signed_for(m, opts) }
          update!(trade_state: 6) # 更新为支付中
          return { code: 0, msg: 'success', data: data }.compact
        end
        if quickpay?
          response = HTTParty.post(QuickUrl, body: transform_signed_for(m, opts), headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        else
          response = HTTParty.post(TargetUrl, body: transform_signed_for(m, opts), headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        end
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
        self_trade_id = pr_info[:channel_mch_id] + SecureRandom.hex(10)
        self.update(self_trade_id: self_trade_id)
        head = {
          version: '2.0.0',
          msgType: '0001',
          chanId: '99',
          merchantNo: pr_info[:channel_mch_id],
          clientDate: Time.current.strftime('%Y%m%d%H%M%S'),
          tranFlow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
          tranCode: 'QP0002',
        }
        body_data = {
          merOrderId: self_trade_id,
          custId: id,
          custName: self[:account_name],
          custIdNo: self[:idcard_num],
          custIdType: 0,
          cardNo: self[:account_num],
          storableCardNo: self[:account_num].sub(/(\d{6}).*(\d{4})/, '\1\2'),
          expiredDate: opts[:expired_date],
          cvv2: opts[:cvv2],
          amount: self[:total_fee].to_yuan, # 订单金额
          # payamt: self[:total_fee].to_yuan, # 实际支付金额
          phoneNo: self[:mobile],
        }.compact_blank
        # 如果是外收手续费的情况，需要特殊处理
        if pr_info[:is_out_fee]
          body_data.merge!({
            payamt: self[:total_fee].to_yuan, # 实际支付金额
            amount: self[:settle_fee].to_yuan, # 订单金额
          })
        end
        { message: { data: { body: body_data, head: head } }, format: 'xml' }
      end

      def doc_for_pay(opts)
        return doc_for_gateway if gateway_pay?
        return doc_for_quickpay if quickpay?
        pr_info = pay_route.basic_info
        self_trade_id = pr_info[:channel_mch_id] + SecureRandom.hex(10)
        self.update(self_trade_id: self_trade_id)
        head = {
          platmerid: pr_info[:channel_mch_id],
          tranflow: self_trade_id,
          trancode: (micro_pay? ? 'QR1015' : 'QR1008'),
          clienttime: Time.current.strftime('%Y%m%d%H%M%S')
        }
        body_data = {
          merid: '',
          payamount: (self[:total_fee].to_d / 100).to_s, # 实际支付金额
          amount: (self[:total_fee].to_d / 100).to_s, # 订单金额
          # subappid: '', # 公众号和小程序必传
          # subpayuserid: '', # 付款人id openid
          agentid: AgentIds[pay_type],
          remark: attach.to_s, # 用于展示付款用途
          commodityname: body.to_s, # 商品名称
          notifyurl: Url_V2_Notifies.url_for(self),
          spbillcreateip: (self.spbill_create_ip.to_s.empty? ? '127.0.0.1' : self.spbill_create_ip.to_s),
          orderExpireTime: time_expire ? ((time_expire.to_i - created_at.to_i) / 60).to_s : '5' # 订单失效时间
        }
        if micro_pay?
          body_data.merge!({
            authcode: auth_code
          })
        end
        if jsapi_pay? || jsminipg_pay?
          body_data.merge!({
            subappid: sub_appid,
            subpayuserid: sub_openid
          })
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        if self.try(:openid)
          body_data.merge!({
            subpayuserid: openid,
            subappid: self.try(:appid) ? appid : (pay_type_wechat? ? 'wx26a0ffd6bfa99df7' : '2016101502183655')
          })
        end
        # 统一传buyer_id
        if self.try(:buyer_id)
          body_data.merge!({
            subpayuserid: buyer_id,
            subappid: self.try(:appid) ? appid : '2016101502183655'
          })
        end
        # 如果是外收手续费的情况，需要特殊处理
        if pr_info[:is_out_fee]
          body_data.merge!({
            payamount: (self[:total_fee].to_d / 100).to_s, # 实际支付金额
            amount: (self[:settle_fee].to_d / 100).to_s, # 订单金额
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
        { message: { data: { body: body_data, head: head } } }
      end

      def doc_for_quickpay
        pr_info = pay_route.basic_info
        head = {
          version: '2.0.0',
          msgType: '0001',
          chanId: '99',
          merchantNo: pr_info[:channel_mch_id],
          clientDate: Time.current.strftime('%Y%m%d%H%M%S'),
          tranFlow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
          tranCode: 'QP0001',
        }
        body_data = {
          merOrderId: self[:self_trade_id],
          accountNo: pr_info[:account_num],
          cardNo: self[:account_num],
          expiredDate: self[:expired_date],
          cvv2: self[:cvv2],
          amount: self[:total_fee].to_yuan, # 订单金额
          # payamt: self[:total_fee].to_yuan, # 实际支付金额
          custName: self[:account_name],
          custIdNo: self[:idcard_num],
          custIdType: 0,
          custId: id,
          phoneNo: self[:mobile],
          phoneVerCode: self[:mobile_code],
          phoneToken: self[:mobile_token],
          storableCardNo: self[:account_num].sub(/(\d{6}).*(\d{4})/, '\1\2'),
          backUrl: Base64.encode64(Url_V2_Notifies.url_for(self)),
          extMsg: self[:attach],
        }.compact_blank
        # 如果是外收手续费的情况，需要特殊处理
        if pr_info[:is_out_fee]
          body_data.merge!({
            payamt: self[:total_fee].to_yuan, # 实际支付金额
            amount: self[:settle_fee].to_yuan, # 订单金额
          })
        end
        { message: { data: { body: body_data, head: head } }, format: 'xml' }
      end

      def doc_for_gateway
        pr_info = pay_route.basic_info
        self_trade_id = pr_info[:channel_mch_id] + SecureRandom.hex(10)
        self.update(self_trade_id: self_trade_id)
        head = {
          version: '7.0.0',
          msgType: '0001',
          chanId: '99',
          merchantNo: pr_info[:channel_mch_id],
          clientDate: Time.current.strftime('%Y%m%d%H%M%S'),
          tranFlow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
          tranCode: 'NT0001',
        }
        body_data = {
          merOrderId: self[:self_trade_id],
          amount: self[:total_fee].to_yuan,
          accountNo: pr_info[:account_num],
          currencyType: '01',
          autoJump: '1',
          waitTime: '3',
          merUrl: Base64.encode64(self[:returl]),
          informMer: '1',
          informUrl: Base64.encode64(Url_V2_Notifies.url_for(self)),
          confirm: '1',
          merBank: self[:bank_code],
          bankInput: '1',
          bankCardType: (self[:account_type] == '00' ? '01' : '99'),
          pdtdnm: body,
        }.compact_blank
        # 如果是外收手续费的情况，需要特殊处理
        if pr_info[:is_out_fee]
          body_data.merge!({
            payamt: self[:total_fee].to_yuan, # 实际支付金额
            amount: self[:settle_fee].to_yuan, # 订单金额
          })
        end
        { message: { data: { body: body_data, head: head } }, format: 'xml' }
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        if quickpay?
          head = {
            version: '2.0.0',
            msgType: '0001',
            chanId: '99',
            merchantNo: pr_info[:channel_mch_id],
            clientDate: Time.current.strftime('%Y%m%d%H%M%S'),
            tranFlow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
            tranCode: 'QP0006',
          }
          body_data = {
            refNo: self[:out_trade_id],
            txnType: 'QP0001',
          }.compact_blank
          { message: { data: { body: body_data, head: head } }, format: 'xml' }
        else
          head = {
            platmerid: pr_info[:channel_mch_id],
            tranflow: pr_info[:channel_mch_id] + SecureRandom.hex(6),
            trancode: 'QR1010',
            clienttime: Time.current.strftime('%Y%m%d%H%M%S')
          }
          body_data = {
            merid: '',
            origtranflow: self_trade_id
          }
          { message: { data: { body: body_data, head: head } } }
        end
      end

      def doc_for_pay_close(opts)
        pr_info = pay_route.basic_info
        head = {
          platmerid: pr_info[:channel_mch_id],
          tranflow: pr_info[:channel_mch_id] + SecureRandom.hex(6),
          trancode: 'QR1016',
          clienttime: Time.current.strftime('%Y%m%d%H%M%S')
        }
        body_data = {
          merid: '',
          origtranflow: self_trade_id
        }
        { message: { data: { body: body_data, head: head } } }
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        {}
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        self_refund_id = pr_info[:channel_mch_id] + SecureRandom.hex(10)
        ro.update(self_refund_id: self_refund_id)
        # if quickpay?
        #   head = {
        #     version: '2.0.0',
        #     msgType: '0001',
        #     chanId: '99',
        #     merchantNo: pr_info[:channel_mch_id],
        #     clientDate: Time.current.strftime('%Y%m%d%H%M%S'),
        #     tranFlow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
        #     tranCode: 'QP0005',
        #   }
        #   body_data = {
        #     merOrderId: self_refund_id,
        #     oriRefNo: self[:out_trade_id],
        #     amount: ro[:refund_fee].to_yuan,
        #     backUrl: Base64.encode64(Url_V2_Notifies.url_for(ro)),
        #     extMsg: ro[:refund_desc],
        #   }.compact_blank
        #   { message: { data: { body: body_data, head: head } }, format: 'xml' }
        # else
        #   head = {
        #     platmerid: pr_info[:channel_mch_id],
        #     tranflow: self_refund_id,
        #     trancode: 'QR1011',
        #     clienttime: Time.current.strftime('%Y%m%d%H%M%S')
        #   }
        #   body_data = {
        #     merid: '',
        #     origtranflow: self_trade_id,
        #     refundamt: (ro[:refund_fee].to_d / 100).to_s,
        #     refundreason: (ro.refund_desc ? ro.refund_desc : '退款')
        #   }
        #   { message: { data: { body: body_data, head: head } } }
        # end
        head = {
          platmerid: pr_info[:channel_mch_id],
          tranflow: self_refund_id,
          trancode: 'QR1011',
          clienttime: Time.current.strftime('%Y%m%d%H%M%S')
        }
        body_data = {
          merid: '',
          origtranflow: self_trade_id,
          refundamt: (ro[:refund_fee].to_d / 100).to_s,
          refundreason: (ro.refund_desc ? ro.refund_desc : '退款'),
          issupportcash: 'Y',
        }
        { message: { data: { body: body_data, head: head } } }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        # if quickpay?
        #   head = {
        #     version: '2.0.0',
        #     msgType: '0001',
        #     chanId: '99',
        #     merchantNo: pr_info[:channel_mch_id],
        #     clientDate: Time.current.strftime('%Y%m%d%H%M%S'),
        #     tranFlow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
        #     tranCode: 'QP0006',
        #   }
        #   body_data = {
        #     refNo: ro[:out_refund_id],
        #     txnType: 'QP0005',
        #   }.compact_blank
        #   { message: { data: { body: body_data, head: head } }, format: 'xml' }
        # else
        #   head = {
        #     platmerid: pr_info[:channel_mch_id],
        #     tranflow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
        #     trancode: 'QR1010',
        #     clienttime: Time.current.strftime('%Y%m%d%H%M%S')
        #   }
        #   body_data = {
        #     merid: '',
        #     origtranflow: ro[:self_refund_id]
        #   }
        #   { message: { data: { body: body_data, head: head } } }
        # end
        head = {
          platmerid: pr_info[:channel_mch_id],
          tranflow: pr_info[:channel_mch_id] + SecureRandom.hex(10),
          trancode: 'QR1010',
          clienttime: Time.current.strftime('%Y%m%d%H%M%S')
        }
        body_data = {
          merid: '',
          origtranflow: ro[:self_refund_id]
        }
        { message: { data: { body: body_data, head: head } } }
      end

    end
  end
end


