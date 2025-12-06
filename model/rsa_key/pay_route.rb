#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class RsaKey
    class PayRoute < RsaKey
      belongs_to :pay_route, class_name: 'Ns::PayRoute'
      index({pay_route_id: 1}, sparse: true)

      def self.fetch!(id, type)
        t = Cache[:pay_route]

        unless t[id].present?
          d     = find_by(pay_route_id: id) # raise exception!
          t[id] = {
            private_key: OpenSSL::PKey::RSA.new(d.private_key), #自身的私钥
            public_key:  OpenSSL::PKey::RSA.new(d.public_key) #对方的公钥
          }
        end

        t[id][type.to_sym]
      end
    end

  end
end
