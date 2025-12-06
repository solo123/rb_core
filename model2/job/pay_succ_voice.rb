#frozen_string_literal: true

module Ns
  class Job
    class PaySuccVoice < self

      FEIYU_URL = 'https://open.gzfyit.com/iot-cloud/v1/third/send'
      APP_KEY = '25451100'
      APP_SECRET = '63b2f59986344e039318255aa376f6b4'

      def get_wifi_price_type
        return '2' if pay_type['wechat']
        return '1' if pay_type['alipay']
        '0'
      end

      def get_33_context
        {
          request_id: SecureRandom.hex(6),
          biz_type: '1',
          broadcast_type: pay_type['wechat'] ? '3' : (pay_type['alipay'] ? '2' : '1'),
          money: total_fee.to_yuan,
        }.to_json
      end

      def get_gprs_context
        type_desc = pay_type['wechat'] ? '微信' : (pay_type['alipay'] ? '支付宝' : '')
        "#{ type_desc }到账#{ total_fee.to_yuan }元"
      end

      def sign doc
        str = doc.stringify_keys.sort.map { |arr| arr.join('=') }.join('&')
        OpenSSL::Digest::MD5.hexdigest(str.to_s + APP_SECRET).upcase
      end

      def perform!
        doc = {
          str: id,
          appKey: APP_KEY,
          type: voice_type,
          device: sn,
        }
        if voice_type == 1 # wifi
          doc.merge!({ price: total_fee, priceType: get_wifi_price_type })
        elsif voice_type == 33
          doc.merge!({ context: get_33_context })
        else # GPRS
          doc.merge!({ context: get_gprs_context })
        end
        doc[:sign] = sign(doc)
        AsyncHttp.json_post(FEIYU_URL, body: doc).notify(self)
        callback do |http|
          r = Json(http.response)
          if r[:code] != 10000
            job_fail debug_doc: r
          else
            job_succ
          end
        rescue
          job_fail debug_doc: ex_debug_info($!)
        end

        errback do |debug_doc|
          job_fail debug_doc: debug_doc
        end
      end

    end
  end
end
