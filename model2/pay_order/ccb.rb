module Ns
  class PayOrder
    class Ccb < self
      # 建行通道
      field :attach, type: String
      field :time_expire, type: String
      field :sub_appid, type: String
      field :sub_openid, type: String

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wechat.scan
        wechat.jsurl
        wechat.micro
        wechat.jsminipg
        wechat.jsapi
        wechat.app
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      # 对应到上游的接口类型 => 建行通道保存 TXCODE 代号就行
      TX_CODE = {
        'wechat.scan'     => '530550',
        'wechat.micro'    => 'PAY100',
        'wechat.jsurl'    => '530550',
        'wechat.jsminipg' => '530590',
        'wechat.jsapi'    => '530590',
        'wechat.app'      => '530590',
      }

      # 公众号，小程序 app
      TRADE_TYPE = {
        'wechat.jsminipg' => 'MINIPRO',
        'wechat.jsapi'    => 'JSAPI',
        'wechat.app'      => 'APP',
      }

      # 主地址
      # HTTP_HOST = 'https://ibsbjstar.ccb.com.cn/CCBIS/ccbMain?CCB_IBSVersion=V6'
      # 具体的 pay_type 对应的地址
      URL = {
        pay:          'https://ibsbjstar.ccb.com.cn/CCBIS/ccbMain?CCB_IBSVersion=V6',
        micro:        'https://ibsbjstar.ccb.com.cn/CCBIS/B2CMainPlat_00_ENPAY',
        pay_query:    'http://120.77.246.215:9091',
        refund:       'http://120.77.246.215:9091',
        refund_query: 'http://120.77.246.215:9091'
      }

      def url_for(m)
        m = :micro if m == :pay && micro_pay?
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
        if m == :pay_close
          # 建行通道直接关闭，不调关闭接口
          self.reload.update trade_state: 3
          st = self.trade_state
          {trade_state: st, trade_info: "#{Response::TRADE_DESC[st]}, close"}.tap {|d| self.update d}
          { code: 0, data: 'success' }
        else
          if micro_pay? && m.in?([:pay, :pay_query, :pay_reverse])
            doc = transform_signed_for(m, opts)
            url = "#{ url_for(:micro) }?MERCHANTID=#{ doc[:MERCHANTID] }&POSID=#{ doc[:POSID] }&BRANCHID=#{ doc[:BRANCHID] }&ccbParam=#{ doc[:ccbParam] }"
            AsyncHttp.form_post(url, body: {}).notify(self)
            comm_callback(m, opts)
          else
            AsyncHttp.form_post(url_for(m), body: transform_signed_for(m, opts)).notify(self)
            comm_callback(m, opts)
          end
        end
      end

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        if micro_pay?
          doc = {
            MERFLAG: '1',
            MERCHANTID: pr_info[:sub_mch_id],
            POSID: pr_info[:ccb_pos_id],
            TERMNO1: '',
            TERMNO2: '',
            BRANCHID: '442000000',
            ORDERID: _id,
            QRCODE: auth_code,
            AMOUNT: (self[:total_fee].to_d / 100).to_s,
            TXCODE: TX_CODE[pay_type],
            PROINFO: 'product',
            REMARK1: (attach ? attach : 'remark1'),
            REMARK2: 'reamrk2',
          }
        elsif jsminipg_pay? || jsapi_pay? || app_pay?
          doc = {
            MERCHANTID: pr_info[:sub_mch_id],
            POSID: pr_info[:ccb_pos_id],
            BRANCHID: '442000000', # 固定
            ORDERID: _id,
            PAYMENT: (self[:total_fee].to_d / 100).to_s,
            CURCODE: '01',
            TXCODE: TX_CODE[pay_type],
            REMARK1: URI.encode(attach ? attach : 'remark1'),
            REMARK2: 'remark2',
            TYPE: '1',
            PUB: pr_info[:channel_key][-30, 30],
            GATEWAY: '0',
            CLIENTIP: (self[:spbill_create_ip] ? self[:spbill_create_ip] : '127.0.0.1'),
            REGINFO: 'reginfo',
            PROINFO: 'product',
            REFERER: 'referer',
            TIMEOUT: (time_expire ? Time.at(time_expire) : (Time.current + 5.minutes)).strftime('%Y%m%d%H%M%S'),
            TRADE_TYPE: TRADE_TYPE[pay_type],
            SUB_APPID: sub_appid,
            SUB_OPENID: sub_openid
          }
          # 建行做MAC用
          doc[:SUB_OPENID] = 'sub_openid' if app_pay?
        else
          doc = {
            MERCHANTID: pr_info[:sub_mch_id],
            POSID: pr_info[:ccb_pos_id],
            BRANCHID: '442000000', # 固定
            ORDERID: _id,
            PAYMENT: (self[:total_fee].to_d / 100).to_s,
            CURCODE: '01',
            TXCODE: TX_CODE[pay_type],
            REMARK1: URI.encode(attach ? attach : 'remark1'),
            REMARK2: 'remark2',
            RETURNTYPE: '3',
            TIMEOUT: (time_expire ? Time.at(time_expire) : (Time.current + 5.minutes)).strftime('%Y%m%d%H%M%S')
          }
        end

        doc
      end

      PAY_QUERY_XML = <<~EOH
        <?xml version="1.0" encoding="GB2312" standalone="yes"?>
        <TX>
          <REQUEST_SN>%{request_sn}</REQUEST_SN>
          <CUST_ID>105000753994555</CUST_ID>
          <USER_ID>poo</USER_ID>
          <PASSWORD>caiYou18</PASSWORD>
          <TX_CODE>%{tx_code}</TX_CODE>
          <LANGUAGE>CN</LANGUAGE>
          <TX_INFO>
            <KIND>1</KIND>
            <ORDER>%{order_id}</ORDER>
            <DEXCEL>1</DEXCEL>
            <NORDERBY>2</NORDERBY>
            <PAGE>1</PAGE>
            <STATUS>3</STATUS>
            <Mrch_No>%{mch_no}</Mrch_No>
          </TX_INFO>
        </TX>
      EOH
      def doc_for_pay_query(opts)
        if micro_pay?
          pr_info = pay_route.basic_info
          {
            MERFLAG: '1',
            MERCHANTID: pr_info[:sub_mch_id],
            POSID: pr_info[:ccb_pos_id],
            TERMNO1: '',
            TERMNO2: '',
            BRANCHID: '442000000',
            ORDERID: _id,
            QRYTIME: '1',
            QRCODETYPE: '2',
            TXCODE: 'PAY101'
          }
        else
          data = {
            request_sn: rand(1000000000000000..9999999999999999),
            tx_code: '5W1002',
            order_id: _id,
            mch_no: pay_route.channel_mch_id
          }
          { requestXml: format(PAY_QUERY_XML, data) }
        end
      end

      def doc_for_pay_close(opts)
        {}
      end

      # 注意：订单生成后不能马上调用关单接口，最短调用时间间隔为5分钟。

      def doc_for_pay_reverse(opts)
        pr_info = pay_route.basic_info
        {
          MERFLAG: '1',
          MERCHANTID: pr_info[:sub_mch_id],
          POSID: pr_info[:ccb_pos_id],
          TERMNO1: '',
          TERMNO2: '',
          BRANCHID: '442000000',
          ORDERID: _id,
          TXCODE: 'PAY103',
          QRCODETYPE: '2'
        }
      end

      REFUND_XML = <<~EOH
        <?xml version="1.0" encoding="GB2312" standalone="yes"?>
        <TX>
          <REQUEST_SN>%{request_sn}</REQUEST_SN>
          <CUST_ID>105000753994555</CUST_ID>
          <USER_ID>poo</USER_ID>
          <PASSWORD>caiYou18</PASSWORD>
          <TX_CODE>%{tx_code}</TX_CODE>
          <LANGUAGE>CN</LANGUAGE>
          <TX_INFO>
            <MONEY>%{money}</MONEY>
            <ORDER>%{order_id}</ORDER>
            <REFUND_CODE>%{refund_code}</REFUND_CODE>
            <Mrch_No>%{mch_no}</Mrch_No>
          </TX_INFO>
        </TX>
      EOH
      def doc_for_refund(opts)
        ro = opts[:refund_order]
        data = {
          request_sn: rand(1000000000000000..9999999999999999),
          tx_code: '5W1024',
          money: (ro[:refund_fee].to_d / 100).to_s,
          order_id: _id,
          refund_code: ro[:_id],
          mch_no: pay_route.channel_mch_id
        }
        { requestXml: format(REFUND_XML, data) }
      end

      REFUND_QUERY_XML = <<~EOH
        <?xml version="1.0" encoding="GB2312" standalone="yes"?>
        <TX>
          <REQUEST_SN>%{request_sn}</REQUEST_SN>
          <CUST_ID>105000753994555</CUST_ID>
          <USER_ID>poo</USER_ID>
          <PASSWORD>caiYou18</PASSWORD>
          <TX_CODE>%{tx_code}</TX_CODE>
          <LANGUAGE>CN</LANGUAGE>
          <TX_INFO>
            <KIND>1</KIND>
            <ORDER>%{order_id}</ORDER>
            <NORDERBY>2</NORDERBY>
            <PAGE>1</PAGE>
            <STATUS>3</STATUS>
            <Mrch_No>%{mch_no}</Mrch_No>
          </TX_INFO>
        </TX>
      EOH
      def doc_for_refund_query(opts)
        data = {
          request_sn: rand(1000000000000000..9999999999999999),
          tx_code: '5W1003',
          order_id: _id,
          mch_no: pay_route.channel_mch_id
        }
        { requestXml: format(REFUND_QUERY_XML, data) }
      end

    end
  end
end


