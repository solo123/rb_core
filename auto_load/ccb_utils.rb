module Ns
  module CcbUtils

    # JAR = Rjb::load(Dir['ccb/jars/*.jar'].join(':'), ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

    # STR              = Rjb::import('java.lang.String')
    # RSA_SIG          = Rjb::import('CCBSign.RSASig')
    # ENC              = Rjb::import("COM.CCB.EnDecryptAlgorithm.MCipherEncryptor")

    module_function

    # 反扫加签
    def micro_sign str, key
      # key = STR.new_with_sig('Ljava.lang.String;', key)
      # str = STR.new_with_sig('Ljava.lang.String;', str)
      # encryptor = ENC.new(key)
      # encryptor.doEncrypt(str)
      doc = { str: str, key: key }
      HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ccb/sign', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
    end

    # 验签
    def ccb_verify sign, str, key
      # sign = STR.new_with_sig('Ljava.lang.String;', sign)
      # str = STR.new_with_sig('Ljava.lang.String;', str)
      # rsa = RSA_SIG.new
      # rsa.setPublicKey(STR.new_with_sig('Ljava.lang.String;', key))
      # rsa.verifySigature(sign, str)
      doc = { sign: sign, str: str, key: key }
      result = HTTParty.post(MyEnv.config[:java_tool_domain] + '/api/ccb/verify', body: doc.to_json, headers: { 'Content-Type' => 'application/json' }).parsed_response
      result
    end

  end
end
