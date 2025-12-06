# frozen_string_literal: true

module Ns
  class PayRoute
    class Zt < self

      # 中投科信

      def basic_info
        {
          _id: _id,
          channel_mch_id: channel_mch_id,
          channel_key: channel_key,
          account_num: self.try(:account_num),
          is_out_fee: self.try(:is_out_fee)
        }
      end

      def sign! doc
        if doc.delete(:format) == 'xml'
          doc[:message].merge!(sign: sign('<data>' + doc[:message][:data].to_multi_xml(false) + '</data>', true))
          xml_str = doc.to_multi_xml
          {
            formatType: 'xml',
            cryptType: 'cert',
            signType: 'cert',
            data: encrypt(xml_str)
          }
        else
          # { message: { data: { body: body, head: head } } }
          # { message: { data: { body: body, head: head }, sign: sign(body) } }
          doc[:message].merge!(sign: sign(doc[:message][:data][:body]))
          # 格式固定如下
          {
            formatType: 'json',
            cryptType: 'cert',
            signType: 'cert',
            data: encrypt(doc.to_json)
          }
        end
      end

      def sign doc, xml = false
        if xml
          str = doc
        else
          str = doc.stringify_keys.to_a.sort.map { |arr| arr.join('=') }.join('&') + '&'
        end
        data = {
          str: str,
          id: id.to_s,
          pwd: channel_key
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/sign', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      def encrypt doc
        data = {
          str: doc
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/encrypt', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      def decrypt str
        data = {
          str: str,
          id: id.to_s,
          pwd: channel_key
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/decrypt', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

      def verify doc, sgntr, xml = false
        if xml
          str = doc
        else
          str = doc.stringify_keys.to_a.sort.map { |arr| arr.join('=') }.join('&') + '&'
        end
        data = {
          str: str,
          sign: sgntr
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/zt/verify', body: data.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
      end

    end
  end
end
