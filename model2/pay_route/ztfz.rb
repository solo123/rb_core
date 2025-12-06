# frozen_string_literal: true

module Ns
  class PayRoute
    class Ztfz < self

      # 中投分账通道

      PLATMERID = 'CF2000733932'

      def basic_info
        {
          _id: _id,
          platmerid: PLATMERID, # 平台商户号，固定
          patrate: 23, # 平台成本费率
          settle_rate: settle_rate, # 客户签约费率
          channel_mch_id: channel_mch_id, # 渠道商户号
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
          id: 'pooul_ztfz.pfx',
          pwd: 'Gogo0529'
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
          id: 'pooul_ztfz.pfx',
          pwd: 'Gogo0529'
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

    end
  end
end
