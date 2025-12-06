# frozen_string_literal: true

module Ns
  class PayRoute
    class Cmbc < self

      # after_create do |s|
      #   doc = {
      #     id: self._id.to_s,
      #     content: s[:channel_key]
      #   }
      #   HTTParty.post('http://120.77.150.102:9988/api/xiaowei/upload_sm2', body: doc.to_json, headers: { 'Content-Type' => 'application/json' })
      # end

      # 分行服务商秘钥信息
      CMBC_BRANCH = {
        1 => 'guangzhou', # 广州分行
        # 2 => 'shanghai', # 上海分行
        3 => 'hangzhou', # 杭州分行
      }

      # 民生小微通道

      def basic_info
        {
          _id: _id,
          sp_mch_id: sp_mch_id,
          channel_mch_id: channel_mch_id,
          channel_key_pwd: channel_key_pwd,
          cmbc_branch: cmbc_branch
        }
      end

      def sign!(doc)
        # sign = sign(doc)
        # context = { sign: sign, body: doc.to_json }
        # business_context = encrypt(context)
        business_context = sign(doc)
        {
          businessContext: business_context,
          merchantNo: "",
          merchantSeq: "",
          reserve1: "",
          reserve2: "",
          reserve3: "",
          reserve4: "",
          reserve5: "",
          reserveJson: "",
          securityType: "",
          sessionId: "",
          source: "",
          transCode: "",
          transDate: "",
          transTime: "",
          version: ""
        }
      end

      def sign doc
        data = {
          key_pass: channel_key_pwd,
          id: (CMBC_BRANCH[cmbc_branch] || channel_mch_id),
          # id: channel_mch_id,
          body: doc.to_json
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/xiaowei/sign', body: data.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      # def encrypt doc
      #   data = {
      #     body: doc.to_json
      #   }
      #   HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/xiaowei/encrypt', body: data.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      # end

      def decrypt context
        data = {
          key_pass: channel_key_pwd,
          id: (CMBC_BRANCH[cmbc_branch] || channel_mch_id),
          # id: channel_mch_id,
          body: context
        }
        HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/xiaowei/decrypt', body: data.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      end

      # def verify doc
      #   data = {
      #     sgntr: doc[:sign],
      #     body: doc[:body]
      #   }
      #   HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/xiaowei/verify', body: data.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      # end

    end
  end
end
