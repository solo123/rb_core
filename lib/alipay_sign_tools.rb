# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module AlipaySignTools

    RSA2 = OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN RSA PRIVATE KEY-----
      MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQDAXFkmrPPr1Vs3Vf
      DopASkMuq103f/gs/gSp13O9+nteczHEpNz0MufHYH+iyYSjoRPWl8lMvCCjIo8PoF
      8N91L+/84m3OID/ATZpfFSndwsoy/xoYxyXCq/CihyNaI28ojJv5RY8p1et/tr+Qiy
      ZmXzf9qZ0UV+fBgIsYhZ/H+gxWiNNg7Ll1sYsY43o2wiJvuZ0TaS0MujMDmR6hkZGu
      nXeOkvmR+4/Wn9eNPZWYFsuL37r1p9ZOBdQAxLIo6SiFajM+Y2zK5QEd9UL2zXXXLs
      rWk99zd1O0DbG16aAeQ+PtGOmsDSjdu2A1SKkYfKqVPpC/Hb9Y4Oq7bQ8i4kLZAgMB
      AAECggEAPI+Wfcerz87PNf+3pfalg3CIVpBqUiZD/hBfvP87rdhmHsBEYHTlaMhEfM
      R1r8iGuZDFGjTaZY/CNQORI7evEnzyKIK9IU0j5Q5JkK/gC3JdKGsKM0zXhY+OZgz3
      w1QuleyW2obcyMYRq5bEfuRgRZCq1xDEZHg8fb5TjHfdUx7IcNU5OZdv/ok5PxWiy8
      wOPdJAUA2J+Rvpdu9DM2QgygGu14KaWeg+BDu1fp1PzLBJ7lWsFipmJK4I/oWXba+J
      LC5rwOqyOh1a4fIRVWUbYMNp9dwAtv2ZvxMyIwptDM4tSScrq7DfRQZfE/MjTbO9MX
      5kGS7FNH+rvn8bY/wZBQKBgQD6M87IEd8Xp5nOLwzEBH6aHDIl6zZfUtyRRKmDOdjd
      6iTtrnyENzuWgD2zL9kQLBDz3FZWRgLLd1UM6NqGQ64UfTrPQwQ/T6mfPrmCDfxYC9
      PNbtlYrZ3zGDsDWka5CcazF0i7jCMGsCMP+c8B+S8bgt0KmSf5AMfM8WZmBABAqwKB
      gQDE0W0BqIBxKASof+ToOsoaCgwGAtErkR8fdWa3LVDzN34/cQY+aJn71nrWAja4fY
      2iAQIMlXWRcc3zirmF5QUx7+WLBgYqdNKT61sgz+weFNJaAownOWgp+I5QboNmPVsb
      VEmjM6XbSLWbFOXwz69K5AhLs+a7eNSDalSOG9lyiwKBgAcOHu6VUm0gVL3zpbCBT/
      CYivF2yHm3pHCUNxN0NiFL0O7C1NAFnrCHvTWoS76g/3lg5S5ZmwqRutw6VK8kiWwa
      e+YMRbpjTK0o36JDMrJo4vgQACD4BFQugrt9eDEPjYLPTUW8leBCZzq0GJo9pI5qCk
      GaP/5Nf1TQGcsWocsxAoGBAKtUi4m3/yeB6JwtyTyHgMsuF81bwm4khG1EK8glgKRY
      mGPtpbvKHtFlocSOZMgxM4vlSL1fldqosNni1yFBfkY8SRu+gLuQuobdiJSFq0t8YK
      jOMucqSAzRPEG0Elp76sVdmESjfyvmnYCErq30fOm6m6Ya0y47PvOvKjAS+jWFAoGA
      YKXoIlUlsFVhLgl7YHhTSxvAXcEmVGzvU0S7HicWoO8Ilt+dmd3FSiYS2Z412xVCdT
      zxH9FfEPBg5pV2ikj5jmbP/S4ZeKBRr13YoA//rvanQ+K2TeOOM6YOCo68x/MDhTt7
      EFX5vMJklRNPxGVmZJ//b8wVAYwSZ+Nwx26bbdA=
      -----END RSA PRIVATE KEY-----
    rsa_key

    # RSA2 = OpenSSL::PKey::RSA.new(<<~rsa_key)
    #   -----BEGIN RSA PRIVATE KEY-----
    #   MIIEogIBAAKCAQEAml/D5JgxfaUJ6W92qsLqfe5zDCrkTwmlsi2M+Cmy46X7FlTv
    #   JOMXOs/b43VAPSRP/ry7/8QehL4gdwjyVa5UlTEdcBrguECoCTbBYvja6OuV4Rp6
    #   kYki4JjJRfqeqbtK2Q9q+hXBiZWx70hLcoMYjWg0ouxGaGhw1kCQl31epCWH69tN
    #   ifIC0UB13c6AbWAMA9Zx8KTjAHTHbVVApKvEgT0eIaqgJoBkj+RvziZ9igTGtDGx
    #   o/N7NhWt90rUkfTMQMfXEnYGHECFNghumeq+ScXxJ3XTAo9Z4zXi8MSJe2K4h3r2
    #   wNULEI8ijuOHbwuD0N9Npqqf40XxFcWJtMBahwIDAQABAoIBAFNpWTxj66HbEf76
    #   xiDATtmahLlXV6NJMCmVKS1RwqH0pjXL0KeauIuDkmlVik8/FqYqrl4lRuQsovgO
    #   cnpPRs6SCjjvnOqRrPnFhzqGAiqGWKaXmxCWC61VgLN6Fk7ZrziXdxMHvFot80W6
    #   R2HpadPGMWKyzdxOSmHJ4xannAKOmJDKYVNAdBVSOEgJ6S6j8Qv8zjuBMPAHrOp8
    #   oNzj01oqrkywlrmPS+23+upIV7ifWCUm0ihtwR2q0Tv07elQsmhLtaQNg0C2c9yf
    #   zuoC3XQxqlL9q45NvopQ2D3IcPuz20sBXtt91AUyhBb46Ii63o52k9RwXvmo5uWN
    #   cumhp7ECgYEA35azL6JKiytr6k5995hyyq0po33tZPpuFKfw/QQ4YkW+TTGBtWdf
    #   6ARu6BgPJF2BhugAUQbwhElU+CM08u11aIQbT0sCAGl7Vto6WsSpSjRg9rVnXLIk
    #   zE8nOiMQ+PAPy9XC22Hjs8D8ucvThy1yLMCPTUEIte+p7Jk70sYvBzkCgYEAsMCJ
    #   BqaOGq/Ibns5BAQ/3iUEdDkaSTQ5iwP1RqjLsjugEWg7zewDmCV/FTIhmX54yjrL
    #   rAzbru51mtXmHEzSh5SUMlu78f1HSqHYgW6SLGk0NIACXuQeJY+5XO0wDnNF3HGL
    #   2X2MCgOUc/xVcWCNZSMOro9nBwkEPVl+nTWKr78CgYBcj6uwjZQklx4+yq3VYXQs
    #   OZGiUFCF3DLUNE5MwIGDFXJZzKPw8FHA4Iz1YnhqSpeDvOncoW3SpfUaIKEb7HgN
    #   g5s2sUur1f8sjn1X9FBNGvAFUkXvFwSq3B3WMIwnMmKntN/NKHI2iS9Wz23LaWH5
    #   6uGoTsMHZqdG/ozIjikL6QKBgA+Zbn5/xJrmWLInfei0104rxjDbuU4spcd3Gfaa
    #   fx/D02S15lFOOyL6bDTar8x0NQTkG4WbvOe7c/WuWxi0TwBYRJwNLJE24Uvc7Na/
    #   g3cX8duQUKU/TMnT3XAuHsentMq32rffNLTNjBSQeJoBA3mhlnIhhd5BFXa0p1AI
    #   oazRAoGAYxr6SyI3Nw0X8057MyOi2U0GfaKmRU6IMWGxx5oPfUot3x27au5R5Oqs
    #   kySpvqgaWLlkjydjDfEBbnTM/DxvguEHJOCRr/Js/C7YJ1sCRuiCuMVfgEPIHzqS
    #   JBownd384ybLf0NHUp/mYDnV1OoEMrhsfdJVD/mHU9w3xaUaHLg=
    #   -----END RSA PRIVATE KEY-----
    # rsa_key

    PUB2 = OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAix9vmXtnFI47v54rR0oi
      lMhT+wKhyWBi0FYLQVKtDO61B49ClxznESx4NezM6K8F2NrJO3jgi5M9+e3t99Vp
      XDyTbubkgE0A7/knsrgzmzw3E0v23+4Ak4dsNTgrA8FQKOeAy8c2aRcvQSFVXSnN
      t+XhEDisfh7/KtmY8vDRIcbS+Poa2mxUAY27Q4BYM/GGfaHxlPOipaHu0N5X3i1I
      9sdv7+56dJ9HblwFdsQ5KKAAeho9BYkn1Y08ETlyK2piaPt38X7Md/CfxtfMC/S/
      44QfSQEidirRFM5wM2EbcsUZlzFDhl9R31+a2OECY5/Z/Ku/0WWM/xD0LQmhEqsL
      gQIDAQAB
      -----END PUBLIC KEY-----
    rsa_key

    module_function

    def signature(doc)
      Base64.strict_encode64 ALIPAY_RSA_KEYS[:pooul_private].sign('sha1', doc.to_signing_str)
    end

    def sign!(doc)
      doc.merge! sign: signature(doc)
    end

    def verify(doc)
      if doc.size == 2
        signature = doc.delete(:sign)
        _, resp_doc = doc.shift
        [
          ALIPAY_RSA_KEYS[:alipay_public].verify('sha1', Base64.strict_decode64(signature), resp_doc.to_json.gsub('\u0026', '&').gsub('/', '\/')),
          resp_doc
        ]
      else
        # 支付宝通知又是一种形式
        signature = doc.extract!(:sign, :sign_type)[:sign]
        [
          ALIPAY_RSA_KEYS[:alipay_public].verify('sha1', Base64.strict_decode64(signature), doc.to_signing_str),
          doc
        ]
      end
    end

    def new_sign!(doc)
      doc.merge!({ sign: Base64.strict_encode64(RSA2.sign('sha256', doc.to_signing_str)) })
    end

    def new_verify(doc)
    end

  end
end


__END__

def v(doc)
        signature = doc.delete(:sign)
        _, resp_doc = doc.shift
        [
          ALIPAY_RSA_KEYS[:alipay_public].verify('sha1', Base64.strict_decode64(signature), resp_doc.to_json.gsub(%r{/|%2F}i, '\/')),
          resp_doc
        ]
end
