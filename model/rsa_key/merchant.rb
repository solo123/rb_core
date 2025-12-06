#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class RsaKey
    class Merchant < RsaKey
      belongs_to :merchant, class_name: 'Ns::Merchant'
      index({merchant_id: 1}, sparse: true)

      def self.fetch(id, type)
        t = Cache[:merchant]

        unless t[id].present?
          d     = self.find_or_create_by(merchant_id: id)
          t[id] = {
            private_key: OpenSSL::PKey::RSA.new(d.private_key),#自身的私钥
            public_key:  OpenSSL::PKey::RSA.new(d.public_key)#对方的公钥
          }
        end

        t[id][type.to_sym]
      end

      before_create do |s|
        pkey            = OpenSSL::PKey::RSA.generate(2048)
        s[:private_key] ||= pkey.to_s
        s[:public_key]  ||= pkey.public_key.to_s #优先使用上传的，否则，自动生成一对
      end

    end
  end
end
