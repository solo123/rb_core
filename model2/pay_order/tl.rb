# frozen_string_literal: true

module Ns
  class PayOrder
    class Tl < self
      # 通联
      field :spbill_create_ip, type: String
      field :goods_tag, type: String
      field :limit_pay, type: String
      field :attach, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String
      field :returl, type: String

      def notify_ack
        'success'
      end

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        cashier.init
        wechat.scan
        wechat.micro
        wechat.jsurl
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
        bank_card.init
        bank_card.credit
        bank_card.deposit
        gateway.b2b
        gateway.b2cdeposit
        gateway.b2ccredit
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      PayTypes = {
        'wechat.scan'     => 'W01',
        'wechat.micro'    => nil,
        'wechat.jsurl'    => 'W02',
        'wechat.jsapi'    => 'W02',
        'wechat.jsminipg' => 'W06',
        'alipay.scan'     => 'A01',
        'alipay.micro'    => nil
      }

      # 主地址
      TargetUrl = 'https://vsp.allinpay.com/apiweb/unitorder'
      RefundUrl = 'https://vsp.allinpay.com/apiweb/posol/refund'
      GatewayUrl = 'https://vsp.allinpay.com/apiweb/gateway'

      URL = {
        pay:          '/pay',
        pay_micro:    '/scanqrpay',
        pay_query:    '/query',
        pay_reverse:  '/cancel',
        refund:       '/cancel',
        # refund:       '/refund',
        refund_query: '/query'
      }

      GATEWAY_URL = {
        pay:          '/pay',
        pay_query:    '/query',
        refund:       '/refund',
        refund_query: '/query'
      }

      def url_for(m)
        return 'https://vsp.allinpay.com/apiweb/tranx/queryorder' if bank_card? && m == :pay_query
        if gateway_pay?
          GatewayUrl + GATEWAY_URL[m]
        else
          if m == :pay && micro_pay?
            TargetUrl + URL[:pay_micro]
          elsif m == :refund
            pr_info = pay_route.basic_info
            return RefundUrl if pr_info[:refund_appid].present?
            pr_info[:refund_another] ? (TargetUrl + '/refund') : (TargetUrl + URL[m])
          else
            TargetUrl + URL[m]
          end
        end
      end

      # 请求上游
      def _forward_for(m, opts)
        if gateway_pay? && m == :pay
          data = { pay_url: url_for(m), pay_info: transform_signed_for(m, opts) }
          update!(trade_state: 6) # 更新为支付中
          return { code: 0, msg: 'success', data: data }.compact
        else
          AsyncHttp.form_post(url_for(m), body: transform_signed_for(m, opts)).notify(self)
          comm_callback(m, opts)
        end
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        if gateway_pay?
          data = {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            charset: 'UTF-8',
            returl: MyEnv.https_prefix + '/front_jumps/to_gateway_pay_detail',
            notifyurl: Url_V2_Notifies.url_for(self),
            trxamt: self[:total_fee].to_s,
            orderid: id,
            randomstr: nonce_str,
          }.compact_blank
          if pay_type['b2b']
            data.merge!({ paytype: 'B2B', })
          elsif pay_type['deposit']
            data.merge!({ paytype: 'B2C', limitpay: 'no_credit' })
          else
            data.merge!({ paytype: 'B2C', limitpay: 'to_credit' })
          end
        else
          data = {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            version: '11',
            trxamt: self[:total_fee].to_s,
            reqsn: id,
            paytype: PayTypes[pay_type],
            randomstr: nonce_str,
            body: body,
            remark: attach,
            validtime: (time_expire ? (((time_expire.to_i - created_at.to_i) / 60) + 1).to_s : '5'), # 最大2880分钟，不填默认5
            notify_url: (micro_pay? ? nil : Url_V2_Notifies.url_for(self)),
            limit_pay: limit_pay,
            goods_tag: goods_tag,
            cusip: spbill_create_ip,
            authcode: (micro_pay? ? auth_code : nil),
          }
          # 20220309 add 通联259号文改造
          if micro_pay?
            terminfo = {
              termno: (self[:termno].present? ? self[:termno] : nil),
              devicetype: '11',
              deviceip: (self[:spbill_create_ip].present? ? self[:spbill_create_ip]: nil),
            }.compact_blank
            data[:terminfo] = terminfo.to_json if terminfo[:termno].present?
          end
          if jsapi_pay? || jsurl_pay? || jsminipg_pay?
            data.merge!({
              sub_appid: sub_appid,
              acct: sub_openid
            })
          end
          # 分账参数
          royalties = RoyaltyParam.royalty_msg(id)
          if royalties.present?
            data.merge!({
              asinfo: royalties.map { |r| "#{ r[:up_merid] }:01:#{ r[:royalty_fee].to_yuan }" unless r[:is_originator] }.join(';')
            })
          end
          # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
          if self.try(:openid)
            data.merge!({
              acct: openid,
              sub_appid: self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'
            })
          end
        end
        data
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        if gateway_pay?
          {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            orderid: id,
            randomstr: nonce_str32
          }
        elsif bank_card?
          {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            trxdate: updated_at.strftime('%m%d'),
            orderid: id,
            resendnotify: '1',
            randomstr: nonce_str32
          }
        else
          {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            version: '11',
            reqsn: id,
            randomstr: nonce_str32
          }
        end
      end

      def doc_for_pay_close(opts)
        {}
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        pr_info = pay_route.basic_info
        {
          orgid: pr_info[:sp_mch_id],
          cusid: pr_info[:channel_mch_id],
          appid: pr_info[:channel_appid],
          version: '11',
          reqsn: nonce_str32,
          trxamt: total_fee.to_s,
          oldreqsn: id,
          randomstr: nonce_str32
        }
      end

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        if gateway_pay?
          {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            reqsn: ro.id,
            trxamt: ro.refund_fee.to_s,
            orderid: id,
            remark: ro[:refund_desc],
            randomstr: nonce_str32
          }
        else
          if pr_info[:refund_appid].present?
            {
              cusid: pr_info[:channel_mch_id],
              appid: pr_info[:refund_appid],
              version: '11',
              trxamt: ro.refund_fee.to_s,
              reqsn: ro.id,
              trxid: self[:ch_trade_id],
              remark: ro[:refund_desc],
              randomstr: nonce_str32,
              signtype: 'RSA',
            }
          elsif pr_info[:refund_another]
            {
              orgid: pr_info[:sp_mch_id],
              cusid: pr_info[:channel_mch_id],
              appid: pr_info[:channel_appid],
              version: '11',
              trxamt: ro.refund_fee.to_s,
              reqsn: ro.id,
              oldreqsn: id,
              remark: ro[:refund_desc],
              randomstr: nonce_str32
            }
          else
            {
              orgid: pr_info[:sp_mch_id],
              cusid: pr_info[:channel_mch_id],
              appid: pr_info[:channel_appid],
              version: '11',
              trxamt: ro.refund_fee.to_s,
              reqsn: ro.id,
              oldreqsn: id,
              # remark: ro[:refund_desc],
              randomstr: nonce_str32
            }
          end
        end
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        if gateway_pay?
          {
            orgid: pr_info[:sp_mch_id],
            cusid: pr_info[:channel_mch_id],
            appid: pr_info[:channel_appid],
            orderid: ro.id,
            randomstr: nonce_str32
          }
        else
          if pr_info[:refund_another]
            {
              orgid: pr_info[:sp_mch_id],
              cusid: pr_info[:channel_mch_id],
              appid: pr_info[:channel_appid],
              version: '11',
              reqsn: ro.id,
              randomstr: nonce_str32
            }
          else
            {
              orgid: pr_info[:sp_mch_id],
              cusid: pr_info[:channel_mch_id],
              appid: pr_info[:channel_appid],
              version: '11',
              reqsn: id,
              randomstr: nonce_str32
            }
          end
        end
      end

    end
  end
end


