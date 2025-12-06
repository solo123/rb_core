#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayRoute
    class CiticWechat < self

      def post_content_type
        Hash.new(:xml)
      end

      def resp_content_type
        Hash.new(:xml)
      end

      def share_key
        # '5d4b801c0f226edfe1a325d0'
        sp_key
      end


      def validated_resp_doc(resp_body, act)

        #puts 'aa', resp_body, 'bb', '|||', act, '--', resp_content_type[act], 'gg'
        #puts "resp_body is #{resp_body}"
        doc = case resp_content_type[act]
                when :json, nil
                  Json(resp_body)
                when :xml
                  Hash.from_simple_xml(resp_body)
                when :qstr
                  Hash.from_qstr(resp_body)
                when :hash
                  resp_body
              end
        # doc
        if !doc[:sign] && doc[:return_msg]
          return doc
        end
        resp_sign_ok?(doc) ? doc : nil
      end

    end
  end
end
