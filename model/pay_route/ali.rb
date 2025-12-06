#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class PayRoute
    class Ali < PayRoute
      CONF = {
        # appid: 'wx9c278f102668cb75',
        # mch_id: '1273031301',
        # key: '43fhfdh7bHBhsB82010182B322UOQQ32',
        # rootca_file_name: certs_dir + 'rootca.pem',
        # p12_file_content: File.read(certs_dir + 'apiclient_cert.p12'),
        # notify_url: 'https://' + AppConfig[:base_uri] + '/pay/wechat/notify'
      }

      HTTP_HOST = 'https://openapi.alipay.com/gateway.do'

      PATH = {
        micropay: '/pay/micropay', # 刷卡支付：
        query:    '/pay/orderquery' # 查询订单:
      }

      COMM_DOC = {
        format: 'JSON',
        charset: 'utf-8',
        sign_type: 'RSA',
        version: '1.0'
      }

      def with_comm_doc!(doc)
        # doc.merge!(
        #   **self.comm_doc.symbolize_keys,
        #   **COMM_DOC,
        #   notify_url: notify_url,
        #   timestamp: ts_str
        # )
        doc.m_merge!(comm_doc, COMM_DOC, notify_url: notify_url, timestamp: ts_str)
      end

      def ts_str
        Time.current.to_s.to(18)
      end

      # warn: doc mutable!
      def post(act, doc)
        url = HTTP_HOST + PATH[act]
        # doc = {**doc, **self.conf, **CONF}
        super(url, doc.with_comm_doc!.sign_by!(self).to_simple_xml)
      end

      def validated_resp_doc(resp_body)
        # 同步通知
        # if (k = doc.keys.find {|e| e =~ /\Aalipay.*?response\z/i})
        doc = Json(resp_body)
        sign = doc.delete(:sign)
        json_str  = doc.values.first
        rsa_verify?(sign, json_str.gsub('/', '\/')) ? Json(json_str) : nil
      end

      def validated_notify_doc(post_body)
        # 异步通知
        doc = Querystr(post_body)
        sign = doc.extract!(:sign, :sign_type)[:sign]
        str = doc.to_signing_str remove_blank: false
        rsa_verify?(sign, str) ? doc : nil
      end

    end
  end
end

