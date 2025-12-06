#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Wechat < self
      #微信支付
      field :spbill_create_ip, type: String
      field :attach, type: String
      field :goods_tag, type: String
      field :limit_pay, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String
      field :scene_info, type: String

      PAY_TYPE = %w[
        wechat.scan
        wechat.jsapi
        wechat.jsminipg
        wechat.wap
        wechat.app
        wechat.micro
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      # JSAPI--公众号支付、NATIVE--原生扫码支付、APP--app支付，统一下单接口trade_type的传参可参考这里
      # MICROPAY--刷卡支付，刷卡支付有单独的支付接口，不调用统一下单接口
      TRADE_TYPE = {
        'wechat.scan'     => 'NATIVE',
        'wechat.jsapi'    => 'JSAPI',
        'wechat.jsminipg' => 'JSAPI',
        'wechat.app'      => 'APP',
        'wechat.wap'      => 'MWEB'
        # 'common.micro' => 'MICROPAY'
      }

      HTTP_HOST = 'https://api.mch.weixin.qq.com'
      URL = {
        pay:          '/pay/unifiedorder',
        micro:        '/pay/micropay',
        pay_query:    '/pay/orderquery',
        pay_close:    '/pay/closeorder',
        pay_reverse:  '/secapi/pay/reverse',
        refund:       '/secapi/pay/refund',
        refund_query: '/pay/refundquery',
      }
      def url_for(m)
        m = :micro if m == :pay && micro_pay?
        HTTP_HOST + URL[m]
      end

      CONN_OPTS = {
        ssl: {
          private_key_file: 'cert2/wechat/apiclient_key.pem', # 相对于pwd?
          cert_chain_file:  'cert2/wechat/apiclient_cert.pem',
          verify_peer:      false
        }
      }
      def _forward_for(m, opts)
        conn_opts = m.in?(%i[pay_reverse refund]) ? CONN_OPTS : nil
        AsyncHttp.xml_post(url_for(m), body: transform_signed_for(m, opts), conn_opts: conn_opts).notify(self)
        comm_callback(m, opts)
      end

      # 支付订单的字段白名单
      FLIST = %i[
          body total_fee spbill_create_ip auth_code sub_appid
          sub_openid buyer_id device_info openid limit_pay attach
        ]
      def doc_for_pay(_opts)
        doc = slice(*FLIST) + pay_route.basic_info + {
          out_trade_no: id,
          notify_url:   micro_pay? ? nil : Url_V2_Notifies.url_for(self),
          time_start:   time_start&.strftime('%Y%m%d%H%M%S'),
          time_expire:  time_expire&.strftime('%Y%m%d%H%M%S'),
          trade_type:   TRADE_TYPE[pay_type]
        }

        if jsapi_pay?
          biz = self.merchant[:business]
          store_info = {id: self[:merchant_id], name: biz.dig(:short_name), area_code: biz.dig(:area_code), address: biz.dig(:address)}#.compact
        end

        h5_info = case self[:mch_app_type]
                  when /ios/i
                    {
                      type:      'IOS',
                      app_name:  self[:mch_app_name],
                      bundle_id: self[:mch_app_id]
                    }
                  when /and/i
                    {
                      type:         'Android',
                      app_name:     self[:mch_app_name],
                      package_name: self[:mch_app_id]
                    }
                  when /wap/i
                    {
                      type:     'Wap',
                      wap_name: self[:mch_app_name],
                      wap_url:  self[:mch_app_id]
                    }
                  else nil
                  end
        scene_info = {store_info: store_info, h5_info: h5_info}.compact
        doc[:scene_info] = scene_info.to_json if scene_info.present?
        doc
      end

      def doc_for_pay_query(_opts)
        pay_route.basic_info.merge(sub_appid: sub_appid, out_trade_no: id)
      end

      alias doc_for_pay_close doc_for_pay_query
      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。
      alias doc_for_pay_reverse doc_for_pay_query

      # --------
      RFLIST = %i[refund_fee sub_appid refund_desc]

      def doc_for_refund(opts)
        ro = opts[:refund_order]
        ro.slice(*RFLIST) + pay_route.basic_info + {
            total_fee:      total_fee,
            out_trade_no:   id,
            out_refund_no:  ro.id,
            notify_url:     Url_V2_Notifies.url_for(ro),
        }
      end

      def doc_for_refund_query(_opts)
        pay_route.basic_info.merge(out_trade_no: id)
      end

    end
  end
end


