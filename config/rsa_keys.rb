# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  POOUL_JWT_RSA_KEYS = {
    private: OpenSSL::PKey::RSA.new(<<~rsa_key),
      -----BEGIN RSA PRIVATE KEY-----
      MIICXQIBAAKBgQC+Vd3j0McNfR3VvT7mZp/7M6ULFJSc3dh3/56JP8DZk+cDlXC2
      LR0z0OELJeyTitFeBjpPWzWH3OOFI/OL3nD5/oNZfK+wHd4Tzxj2SdWlyuqRhNv3
      xG2obUUYZ9urUvkCvxL1SclaXW7cq22V/TTNSgJq7CGdc+q/XLNqcmLt7QIDAQAB
      AoGBAIKCynWOEQ90vWJ0M480y3oqPX9Ni2HM1MPjqUefSZNn0T4p2HFymdWP4uAM
      Dx5UT5/TUWRcvGX+1pvSvQspafkySAjJ8R8Dct4gc1/A1Z8JenHG8IDu2sLBR1ho
      CKMCbz1skiXzaqj0eZgh2Q7tBK7U/DyIdt1s2mQdkmrq7LYZAkEA7Qy0H+kiqAqH
      GhYlqxyFugWafNZHZxPB4tC35GJRNtinBhwadYxorXDMU0GV3tvdagLhBe/VXRpw
      tW+tvqQ9DwJBAM2NJFfDUqHrd4q4pGmB/jLFKJucmKK9Oyjy25bk2tmcIF0UDaV8
      thTskkdfATBohi36/tORznLClX+LPWI/3UMCQFc9QKEp1KZRUY1JL0287n4ah9N/
      rMGDpOxLchHsGQV9UGLQPvCZ3wBNrfTKA1UER4U3UAc2T6i3DVnIowGxQgMCQGoW
      29gULrT1lAhcDjeKaUmI6tGN/FWaN0uGNQHncnD4HNgNfpGYEV4xT7pYdYOnnwFi
      V12ZFqWyeniOxArOjYMCQQCle+TuUOaPuVwaJouJIMVXdcjr3QRkdsN78hjFXaK2
      6xT0CQei830TGtZNp3XlZiAS+E3YjbxIDqRrieuuHQHg
      -----END RSA PRIVATE KEY-----
    rsa_key

    public: OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQC+Vd3j0McNfR3VvT7mZp/7M6UL
      FJSc3dh3/56JP8DZk+cDlXC2LR0z0OELJeyTitFeBjpPWzWH3OOFI/OL3nD5/oNZ
      fK+wHd4Tzxj2SdWlyuqRhNv3xG2obUUYZ9urUvkCvxL1SclaXW7cq22V/TTNSgJq
      7CGdc+q/XLNqcmLt7QIDAQAB
      -----END PUBLIC KEY-----
    rsa_key
  }

  POOUL_INSIDE_JWT_RSA_KEYS = {
    private: OpenSSL::PKey::RSA.new(<<~rsa_key),
      -----BEGIN RSA PRIVATE KEY-----
      MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDRhGEyYPxeI8B/
      ByoDl537tvOYybQaZ6Xq5GuyU2i3qNN3m5gdHCKI+bFg8nLw0e4JL/a6HbR/Gxrs
      7BbfpdYkZ9OSnQl0WDFofVCjnaifYAxVfh2U+/mRkp3nmExbz7Robk+c+uN+eLp2
      5g4a99q+3Pd0eCv9bGbnDjvUe2AHozIRMshl4JrRXzD9M+shNrnW1G5UzN/l3qKA
      MhyBRFti1WRI0Hc2cpK7IBGL/m6BHwN22gx7rEoZYriCSYiJgB7biufaRdY/ezQh
      tAa5G7oCosyjt/f4j3eEqg+q2HiiWEtkZsPa2BnOb9gBf+hw4qwNmh1hsSLQLUzc
      3x7xlO21AgMBAAECggEAMgqhQGwjusRlRLHMWiFLbYSL+BEtACWDXnACPQxo9XzQ
      TUAPe9xtbzPcJuChjV1GslEPZ/KSWs15h973s6EjXXyi7uCtEmnCG0fbC8krLi29
      pGnD3QK14AwZxOf+TOt2Fn9Kap8N2PYy6xUVh2FtkKqsO9g8AYJzrXob1itFi20D
      VfLgtO6kyC/HJgJ9yR0Un+aMyaPHfQe55KH0T4hxr7CnTxfOG5B8pXG4I2YMLxZa
      Ehbr4IWxK1E0erhucyq/lqyhwAR8HQthvgNY9kh4UBeumXjG0LD4l4RkQqMGvq3o
      0hrb+JzozfOHKfYLItq1duAovBcThEUY1Xc2eyHAvQKBgQDy1WHjMNNTSyuLkGTA
      y4zqu6fuT9pJupIav8F2NA0RDofrA48Pldf5bYnMvOXiUY1cQ9cqSkn/WF7O1p0E
      wpdO6Xore/AAlrTLLGUPFTPI2tCz1KhL6s/GJf4FKnb5PmGIkODKvRommYW+4lK3
      s9+WZmNZwiVHb7et7JZVQn45MwKBgQDc4I2mhdacPors+vQpvGfa1TByV/zKMk/F
      D0F7zd2yHS6H2MGwDmZLB9g3vVkXDSIxfME0I5ZvkXdQl4a/vWdzXwAYnVzIgF7v
      9bMTJ6cBDzkrUeBSEAJdxeMDRbIN+bq/W9x8+fGK0SU37Q/2hG1mtr2dblJgaqNt
      vAfDL3xNdwKBgGQhuQuFxp5CEOKr19/oD2N7nfOW2dwtIrIFADFNpVWzODigbw1u
      LHCdyoSyH9kC59dz4fV+TKUOO4nu1TBxTRMtE0N7B6w2eLaOx91AUOox0H1W407q
      tGJwqB5ZNFXycyVtGESBVZc1FwFvMcyuTzQlZDJO7DBY0NTXCeZ+VK4hAoGBAMjG
      4lwtqvCqNXTHhezuU2VrhzdZXfOamkJh5L+aWdzPg/1+fkoAPOIVRmkcmIBIsv1T
      DvjLJLNUAqZipt1iWUhZYef+G1oyvpnXuSk/USK4aNpE+ej+nngJKptN3lWv3R6X
      bSy5suPhy7gzqOAIbr4AfQo/P2hfZyGX22KEprRvAoGBAMMGlNAwNcKSXwrngp7f
      KEJ+XTuF3IGwbJA8mu1zEo6h3OUMjrB8INHhndIeJtnGNRU4jq8g09P0FWb73ZDv
      a7rNjUUkR1AD5k54jeWatOMmCzp8TQs7SVMXw8Zj7tn202Mhn6F96evnRB0NtWcI
      KvPBS9GMf00m9xamfE9/LE42
      -----END RSA PRIVATE KEY-----
    rsa_key

    public: OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA0YRhMmD8XiPAfwcqA5ed
      +7bzmMm0Gmel6uRrslNot6jTd5uYHRwiiPmxYPJy8NHuCS/2uh20fxsa7OwW36XW
      JGfTkp0JdFgxaH1Qo52on2AMVX4dlPv5kZKd55hMW8+0aG5PnPrjfni6duYOGvfa
      vtz3dHgr/Wxm5w471HtgB6MyETLIZeCa0V8w/TPrITa51tRuVMzf5d6igDIcgURb
      YtVkSNB3NnKSuyARi/5ugR8DdtoMe6xKGWK4gkmIiYAe24rn2kXWP3s0IbQGuRu6
      AqLMo7f3+I93hKoPqth4olhLZGbD2tgZzm/YAX/ocOKsDZodYbEi0C1M3N8e8ZTt
      tQIDAQAB
      -----END PUBLIC KEY-----
    rsa_key
  }

  ALIPAY_RSA_KEYS = {
    pooul_private: OpenSSL::PKey::RSA.new(<<~rsa_key),
      -----BEGIN RSA PRIVATE KEY-----
      MIICXQIBAAKBgQDKs8tcdYpfIdLEQoN7X3lwIxLowIhQUl3Dt2MIDIzr7m89T8sQ
      Ok8UZi35FNOIX4fKTVhz4dVSzjogJqrbtK8jCFN9aYhNTQsNnPR1/C19fmggxgoA
      wOlGYlWdv5i4dVuoHMPoAaaVNW7xQcdti/nEZ8hxvXFipPDroBji7q3I7QIDAQAB
      AoGAJLNtDK6TgSoEmVhZqgrdV/phwBasF67yHy+jFKABG+6t4XIDGEsWamEdzc2B
      h12UnoJmk4S+NSH10EBwCxup4eEEwTnG2N/1O4lGmN+8sX+kzl4DxkcBz2SIuTFX
      ZpSPvpkv1Fua1uzuHxfkHMIQTpz4zEC0zOM6PsmNhn+pZdkCQQD7/+PvP1ZZP4a4
      pns/rztCVbqRZ6TZNevOZiN3GsbE+ZOpB861K76P1QS2AGkLVrrtbPDUA/vjj+eg
      Kb2eMyVjAkEAzeuQMHTVJlHQ4Wko5eHGkFWUyculU7MLDDsfdEZe2wG/V9oCs34b
      Nv01S0mdM4Htcm5KNdITWUfF/+1rMHcRbwJAVBjmiV46w9gGbrLoaK1i+lU/yOys
      v+xVwHCnn0TpVqzvkTZQzndFxhxR0Sc75xPPmBKGIEsgEaZhpzqm1Be/fwJBAKaE
      CsFkeMjX+FWPOCdM/8jPq9XS/ApHCnQFi1X3YdUwAI8GGJEVNOSutV4AVULFmkGi
      thf3nPXheFeQodE7N7kCQQCyMWH2tD7du+WVUwUjw7cwKnqrXHeXhIHYyR+qLyIv
      67qe0FC3zeKhG2fK2R1nF/2/ezcTBg4WoarBmNB81iS+
      -----END RSA PRIVATE KEY-----
    rsa_key

    alipay_public: OpenSSL::PKey::RSA.new(<<~rsa_key),
      -----BEGIN PUBLIC KEY-----
      MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDDI6d306Q8fIfCOaTXyiUeJHkr
      IvYISRcc73s3vF1ZT7XN8RNPwJxo8pWaJMmvyTn9N4HQ632qJBVHf8sxHi/fEsra
      prwCtzvzQETrNRwVxLO5jVmRGi60j8Ue1efIlzPXV9je9mkjzOmdssymZkh2QhUr
      CmZYI/FCEa3/cNMW0QIDAQAB
      -----END PUBLIC KEY-----
    rsa_key

    pooul_public: OpenSSL::PKey::RSA.new(<<~rsa_key)
      -----BEGIN PUBLIC KEY-----
      MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDKs8tcdYpfIdLEQoN7X3lwIxLo
      wIhQUl3Dt2MIDIzr7m89T8sQOk8UZi35FNOIX4fKTVhz4dVSzjogJqrbtK8jCFN9
      aYhNTQsNnPR1/C19fmggxgoAwOlGYlWdv5i4dVuoHMPoAaaVNW7xQcdti/nEZ8hx
      vXFipPDroBji7q3I7QIDAQAB
      -----END PUBLIC KEY-----
    rsa_key
  }

end

__END__
private_key = OpenSSL::PKey::RSA.new(POOUL_PRIVATE_KEY)
public_key = OpenSSL::PKey::RSA.new(POOUL_PUBLIC_KEY)

h = {a:11, b:21, c:'ABC'}

s = JSON::JWT.new(h).sign(private_key, :RS256).to_s
JSON::JWT.decode s, public_key
