# frozen_string_literal: true

module Ns
  class PayOrder
    class Cmbc < self
      # 民生小微通道
      field :attach, type: String
      field :time_expire, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.scan
        wechat.micro
        wechat.jsapi
        wechat.jsminipg
        alipay.scan
        alipay.micro
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      # 对应到上游的接口类型 => 建行通道保存 TXCODE 代号就行
      TRADE_TYPE = {
        'wechat.scan'     => 'API_WXQRCODE',
        'wechat.micro'    => 'API_WXSCAN',
        'wechat.jsapi'    => 'H5_WXJSAPI',
        'wechat.jsminipg' => 'H5_WXJSAPI',
        'alipay.scan'     => 'API_ZFBQRCODE',
        'alipay.micro'    => 'API_ZFBSCAN',
      }

      # 主地址
      # 具体的 pay_type 对应的地址
      URL = {
        pay:          'https://epay.cmbc.com.cn/appweb/appserver/lcbpPay.do',
        pay_query:    'https://epay.cmbc.com.cn/appweb/appserver/paymentResultSelectNew.do',
        refund:       'https://epay.cmbc.com.cn/appweb/appserver/cancelTrans.do',
        refund_query: 'https://epay.cmbc.com.cn/appweb/appserver/paymentResultSelectNew.do'
      }

      def url_for(m)
        URL[m]
      end

      # CONN_OPTS = {
      #   ssl: {
      #     private_key_file: 'cert2/wechat/apiclient_key.pem',
      #     cert_chain_file:  'cert2/wechat/apiclient_cert.pem',
      #     verify_peer:      false
      #   }
      # }
      def _forward_for(m, opts)
        AsyncHttp.json_post(url_for(m), body: transform_signed_for(m, opts)).notify(self)
        comm_callback(m, opts)
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        doc = {
          platformId: PayRoute::Cmbc::CMBC_BRANCH[pr_info[:cmbc_branch]] ? pr_info[:sp_mch_id] : pr_info[:channel_mch_id],
          # platformId: pr_info[:channel_mch_id],
          merchantNo: pr_info[:channel_mch_id],
          selectTradeType: TRADE_TYPE[pay_type],
          deviceInfo: device_info,
          amount: total_fee.to_s,
          orderInfo: body,
          merchantSeq: _id,
          mchSeqNo: _id,
          transDate: created_at.strftime('%Y%m%d'),
          transTime: created_at.strftime('%Y%m%d%H%M%S%L'),
          notifyUrl: Url_V2_Notifies.url_for(self),
          remark: micro_pay? ? Base64.encode64(auth_code) : '',
          inExtData: ''
        }
        if jsapi_pay? || jsminipg_pay?
          doc.merge!({
            subOpenId: sub_openid,
            subAppId: sub_appid
          })
        end
        # 特殊处理 普尔前端固码及小程序支付时，使用的参数是openid，尤其注意预下单
        if self.try(:openid)
          doc.merge!({
            subOpenId: openid,
            subAppId: self.try(:appid) ? appid : 'wx26a0ffd6bfa99df7'
          })
        end

        doc
      end

      def doc_for_pay_query(opts)
        pr_info = pay_route.basic_info
        {
          platformId: PayRoute::Cmbc::CMBC_BRANCH[pr_info[:cmbc_branch]] ? pr_info[:sp_mch_id] : pr_info[:channel_mch_id],
          # platformId: pr_info[:channel_mch_id],
          merchantNo: pr_info[:channel_mch_id],
          merchantSeq: _id,
          mchSeqNo: _id
        }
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
        {
          platformId: PayRoute::Cmbc::CMBC_BRANCH[pr_info[:cmbc_branch]] ? pr_info[:sp_mch_id] : pr_info[:channel_mch_id],
          # platformId: pr_info[:channel_mch_id],
          merchantNo: pr_info[:channel_mch_id],
          merchantSeq: _id,
          mchSeqNo: ro._id,
          orderAmount: ro[:refund_fee].to_s,
          orderNote: ro[:refund_desc],
          reserve: '备注信息'
        }
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        pr_info = pay_route.basic_info
        {
          platformId: PayRoute::Cmbc::CMBC_BRANCH[pr_info[:cmbc_branch]] ? pr_info[:sp_mch_id] : pr_info[:channel_mch_id],
          # platformId: pr_info[:channel_mch_id],
          merchantNo: pr_info[:channel_mch_id],
          merchantSeq: _id,
          mchSeqNo: ro._id
        }
      end

    end
  end
end


