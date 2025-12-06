#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module RsaKeyFileBase
    # should be cached!
    PATH = '../.rsa_keys/'

    CHANNEL_KEYS = {}

    MERCHANT_KEYS = {
      private: Hash.new { |h, k| h[k] = keypair!(k, :private) },
      public:  Hash.new { |h, k| h[k] = keypair!(k, :public) }
    }

    module_function

    def channel_fetch!(key_name, type = :public)
      base = key_name + '.' + type.to_s
      fn = PATH + 'channel/' + base
      # 获取不到渠道的key，则抛异常
      CHANNEL_KEYS[base] ||= OpenSSL::PKey::RSA.new(File.read fn)
    end

    def merchant_fetch(key_name, type = :public)
      # 获取不到，则自动生成
      MERCHANT_KEYS[type.to_sym][key_name]
    end

    # 应用自身的公私钥
    def app(type = :private)
      merchant_fetch('MainApp', type)
    end

    # lazy build rsa_key_paire
    def keypair!(key_name, type)
      base = "#{PATH}merchant/#{key_name}."
      fn = base + type.to_s

      unless File.exist?(fn)
        pkey  = OpenSSL::PKey::RSA.generate(1024)
        File.write base + 'private', pkey.to_s
        File.write base + 'public', pkey.public_key.to_s
      end

      OpenSSL::PKey::RSA.new(File.read fn)
    end

  end
end
