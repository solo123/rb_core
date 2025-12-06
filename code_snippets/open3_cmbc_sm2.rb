require 'open3'

module Util
  module Sign
    extend self

    def sign_and_encrypt(params, settings)
      jar_path = Dir.glob("/Users/hww/work/pooul/h5_api/java_lib/*.jar").join(':')
      jar = Rjb::load(jar_path, ['-Djava.awt.headless=true','-Xms16m', '-Xmx32m'])

      su = Rjb::import("cfca.util.SignatureUtil2")
      str = Rjb::import('java.lang.String')
      ku = Rjb::import("cfca.util.KeyUtil")
      mechanism = Rjb::import("cfca.sm2rsa.common.Mechanism")
      jc = Rjb::import("cfca.util.cipher.lib.JCrypto")
      xc = Rjb::import("cfca.x509.certificate.X509Cert")
      eu = Rjb::import("cfca.util.EnvelopeUtil")

      pry
      sm2_path = str.new_with_sig('Ljava.lang.String;', '/Users/hww/work/pooul/h5_api/5068.sm2')
      sm2Pass = str.new_with_sig('Ljava.lang.String;', '123123')
      custPrivateKey = ku.getPrivateKeyFromSM2(sm2_path, sm2Pass)
      pry

      jc.getInstance().initialize(jc.JSOFT_LIB, nil)
      session = jc.getInstance.openSession(jc.JSOFT_LIB)

      params_str = str.new_with_sig('Ljava.lang.String;', params[:body].to_json).getBytes("UTF8")

      su_instance = su.new

      sign_str = su_instance.p1SignMessage(mechanism.SM3_SM2, params_str, custPrivateKey, session)

      encrypt_raw = {}
      encrypt_raw[:sign] = sign_str
      encrypt_raw[:body] = params[:body].to_json

      params_with_sign_str = str.new_with_sig('Ljava.lang.String;', encrypt_raw.to_json).getBytes("UTF8")
      cert = File.read(File.expand_path("/Users/hww/work/pooul/h5_api/cmbcTest.cer", __FILE__))
      xc_instance = xc.new(cert)
      encrypt_str = eu.envelopeMessage(params_with_sign_str, mechanism.SM4_CBC,[xc_instance])

      return encrypt_str
    end

    def verify? params, signature
      key = File.read(File.expand_path("../../public.pem", __FILE__))
      rsa = OpenSSL::PKey::RSA.new(key)
      return rsa.verify('sha1', signature, Base64.strict_decode64(params))
    end

    def cmbc_sign(str)
      cmd = "java -jar /Users/jimmy/work/sct_cfca/out/artifacts/sct_cfca_jar/sct_cfca.jar -sign"
      o, e, s = Open3.capture3(cmd, stdin_data: str)
      return o
    end

    def cmbc_verify(str, sign)
      cmd = "java -jar /Users/jimmy/work/sct_cfca/out/artifacts/sct_cfca_jar/sct_cfca.jar -verify " + sign
      o, e, s = Open3.capture3(cmd, stdin_data: str)
      return (o == 'true')
    end

    def cmbc_encrypt(str, sign)
      js = {
        sign: sign,
        body: str,
      }
      cmd = "java -jar /Users/jimmy/work/sct_cfca/out/artifacts/sct_cfca_jar/sct_cfca.jar -encrypt"
      o, e, s = Open3.capture3(cmd, stdin_data: js.to_json)
      return o
    end
  end
end
