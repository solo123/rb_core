module Ns
  module AlipayHelpers
    extend ActiveSupport::Concern

    AlipayUrl = 'https://openapi.alipay.com/gateway.do'
    # DevAlipayUrl = 'https://openapi.alipaydev.com/gateway.do'

    # DEV_ALIPAY_RSA_KEYS = { 
    #   pooul_private: OpenSSL::PKey::RSA.new(<<~rsa_key),
    #     -----BEGIN RSA PRIVATE KEY-----
    #     MIIEpQIBAAKCAQEAsfz/mW0Qeh2h0M5zUKLiNsFEmnVprxecDbyN/A2WqqW1bQej
    #     AzX+O4oIvMFCI7jcWnfTKjtG4c+nCrfrtmFmVjocCy//6AgH6YVi8gSqW9gsZbQZ
    #     bzm6sICAI1XK/U0zrQQttPQfBHFIXTUXaUIZ6NiFID3kQ+8xTl/up6xONEvkdF89
    #     px1XZrqVJ5GjDa+GxETK7Kc6fqeRyuFudjU7Z+8jJUcPeu5gTW6xGK0qzpG7gdtj
    #     kAb+exJ4TwaqOO8qszEB5yMj0A9l00xtPWhna8uesdHkJtSNRoNV2nbl5jaIsJ7J
    #     J/dxtx3rhSzBDSbZ3lDI+LvvMfVN0UqYglHK1wIDAQABAoIBAQCWE9oBqHDoRuwW
    #     gL3DFFTiDnymMLJ4LNQs0Px3t41/PlKIKJRPNMu1sGJFpj76l/lVXwvy5CCUbt9O
    #     rl5WXjJIKp9S35pML9lcElin8T8kSlbFOuLnYioEgZWKNeD/TIVyMb/IgL9Wo558
    #     2TNwUYg/SbKWyRkcHyfYChPV1ffrJ1qc0br1F0YJcAi/eVh8juPn835laSK+/fNC
    #     JJS/0pEPVTFukz20SqoKey0DygL2hm/aVr31ahX6I+E7wNu3h8ifzU5vaKo9/y3x
    #     qBPDjP5dZYfjNc6kBu/VnQgjmZI40wPaI5vZqrkUQISm+CeQ5vjoRUC2ypR3BHZo
    #     SkpwMYihAoGBAN71trCBygPheCO3H6DMiWis9xPgZ/jduBUD8xBjSUNkjS+bQEyY
    #     yi8ZdpP4eoU9ddOMbGKL/O/e+KWgmsvP9mTZpQTTmkWEQib0oj6dJokzwHxrRnbS
    #     SJNqMOsl32buZkvCk354okSNwAozGiQSbvXc4X16mt7FDoX9Yl20OM2TAoGBAMxd
    #     OkbiH45L15qsDGyhNt32SOxbK8etpO2u+Mlrcg1QiJWEHK6Ae8aEYuOqz6TEfOJX
    #     IiNCcziP3LGIJWGDGioL7Cuj7do1AKZSeLepULPBGJ5CoHggBhfb7cTkDyh0xyem
    #     wmuW3EUp11NN+UUodWUAIKpCBOtuUvSc2Xw5nLgtAoGBAKrapjWaL+FLbVIJKV6C
    #     fqXNLcV4iJRH66GHFkMvolvXeO3LTbmkuALhw2Fe3xytXVZQXFokJh72wZnCefzH
    #     D2x28CLDuIue70aE3rOWn4oyM0Xkuumg+OamUHhR3GE3PQK/R2F6NfbMnSXzxQtx
    #     aMBVlCIgyv79CMUax79AtOqrAoGAaKzXzLbFsvzl0jONqZZppAciEu4f3obyk0ur
    #     4n9GS8uUKgEhL8Bfpa7pd/Nlp998l/JJagX/PllxkP1LKEcef6rbrP6qNbowOwDD
    #     FE+FJo0hLu6xgtXkSRQ9FTw7B13JJGYl7zW2XTaxM9occ2/lsXX/RTXLj0tS8jfk
    #     rdxUiYECgYEAimPiQQgcJ1pzcJqh77U0RzEj8tBEpDl5UmDUUaq4hbOkW+Jm/2wl
    #     VhRDL2znrTFTiJlIPBhAlfS68fSfeu7gbLM4EACWMzDTvBohgYU6ycXHdGq41kf1
    #     6wcBPVcIYq+0/5c+dXlGGYilmGDHXyriA8cDWV8iyEle0p9An9VGoEs=
    #     -----END RSA PRIVATE KEY-----

    #   rsa_key
    #   pooul_public: OpenSSL::PKey::RSA.new(<<~rsa_key),
    #     -----BEGIN PUBLIC KEY-----
    #     MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAsfz/mW0Qeh2h0M5zUKLi
    #     NsFEmnVprxecDbyN/A2WqqW1bQejAzX+O4oIvMFCI7jcWnfTKjtG4c+nCrfrtmFm
    #     VjocCy//6AgH6YVi8gSqW9gsZbQZbzm6sICAI1XK/U0zrQQttPQfBHFIXTUXaUIZ
    #     6NiFID3kQ+8xTl/up6xONEvkdF89px1XZrqVJ5GjDa+GxETK7Kc6fqeRyuFudjU7
    #     Z+8jJUcPeu5gTW6xGK0qzpG7gdtjkAb+exJ4TwaqOO8qszEB5yMj0A9l00xtPWhn
    #     a8uesdHkJtSNRoNV2nbl5jaIsJ7JJ/dxtx3rhSzBDSbZ3lDI+LvvMfVN0UqYglHK
    #     1wIDAQAB
    #     -----END PUBLIC KEY-----
    #   rsa_key

    #   alipay_public: OpenSSL::PKey::RSA.new(<<~rsa_key),
    #     -----BEGIN PUBLIC KEY-----
    #     MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDIgHnOn7LLILlKETd6BFRJ0Gqg
    #     S2Y3mn1wMQmyh9zEyWlz5p1zrahRahbXAfCfSqshSNfqOmAQzSHRVjCqjsAw1jyq
    #     rXaPdKBmr90DIpIxmIyKXv4GGAkPyJ/6FTFY99uhpiq0qadD/uSzQsefWo0aTvP/
    #     65zi3eof7TcZ32oWpwIDAQAB
    #     -----END PUBLIC KEY-----
    #   rsa_key
    # }

    def comm_doc(addon = {})
      {
        app_id:         '2016101502183655',
        charset:        'utf-8',
        sign_type:      'RSA',
        timestamp:      Time.current.strftime('%F %T'),
        version:        '1.0'
      } + addon
    end

    # {
    #   :alipay_open_auth_token_app_response => {
    #     :code=>"10000",
    #     :msg=>"Success",
    #     :app_auth_token=>"201812BB741c82d319194fffba55c6cf239b9D00",
    #     :app_refresh_token=>"201812BBbe048df940e8415d80ef053f3c085D00",
    #     :auth_app_id=>"2018122662657839",
    #     :expires_in=>31536000,
    #     :re_expires_in=>32140800,
    #     :tokens=>[
    #       {
    #         :app_auth_token=>"201812BB741c82d319194fffba55c6cf239b9D00",
    #         :app_refresh_token=>"201812BBbe048df940e8415d80ef053f3c085D00",
    #         :auth_app_id=>"2018122662657839",
    #         :expires_in=>31536000,
    #         :re_expires_in=>32140800,
    #         :user_id=>"2088702645282008"
    #       }
    #     ],
    #     :user_id=>"2088702645282008"
    #   },
    #   :sign=>"cjKxQvtNxHlnezIKMFzcnFxmpsUkzl56LV6T6PzjeW41Okfae0i/ksodc/VTqA1yeP4IlkoHRhwk7mQtOE1oIx7YiYA5dffpy1FkS3VtKiISLXN9OGg8Vbm08VQAuMlca+mkJL10HxdRuM7zen9t9LI3OIKo7pNPd7etIa5PhUY="
    # }
    def async_alipay_mp_auth auth_code
      addon = {
        # method: 'alipay.open.auth.token.app'
        method: 'alipay.system.oauth.token',
        grant_type: 'authorization_code',
        code: auth_code
      }
      doc = comm_doc(addon)
      # doc.merge!({ sign: Base64.strict_encode64(ALIPAY_RSA_KEYS[:pooul_private].sign('sha1', doc.to_signing_str)) })
      AlipaySignTools.sign!(doc)
      AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)
    end

    def async_alipay_minipg_auth auth_code
      addon = {
        app_id: '2021002180646061',
        sign_type: 'RSA2',
        method: 'alipay.system.oauth.token',
        grant_type: 'authorization_code',
        code: auth_code,
      }
      doc = comm_doc(addon)
      AlipaySignTools.new_sign!(doc)
      AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)
    end

    # def verify doc
    #   signature = doc.delete(:sign)
    #   _, resp_doc = doc.shift
    #   [
    #     ALIPAY_RSA_KEYS[:alipay_public].verify('sha1', Base64.strict_decode64(signature), resp_doc.to_json.gsub('\u0026', '&').gsub('/', '\/')),
    #     resp_doc
    #   ]
    # end

    ALI_CERTIFY_RETURN_URL = {
      allow_user:    '%s/get_new_code?outer_order_no=%s&user_id=%s&id=%s&pre_order_id=%s', # 限制付款人
      user_common:   '%s/user/identify?outer_order_no=%s&user_id=%s' # 用户通用认证
    }
    def ali_certify_init param, mid, type
      return_url = format(ALI_CERTIFY_RETURN_URL[type], MyEnv.config[:mch_domain_url], param[:outer_order_no], curr_uid, mid, param[:pre_order_id])
      return_url = 'alipays://platformapi/startapp?appId=20000067&url=' + CGI.escape(return_url)
      addon = {
        app_id: '2017102009410309',
        method: 'alipay.user.certify.open.initialize',
        biz_content: {
          outer_order_no: param[:outer_order_no],
          biz_code: 'SMART_FACE',
          identity_param: {
            identity_type: "CERT_INFO",
            cert_type: "IDENTITY_CARD",
            cert_name: param[:real_name],
            cert_no: param[:idcard_num]
          },
          merchant_config: { return_url: return_url }
        }.to_json
      }
      doc = comm_doc(addon)
      AlipaySignTools.sign!(doc)
      AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)
    end

    def ali_certify_url certify_id
      addon = {
        app_id: '2017102009410309',
        method: 'alipay.user.certify.open.certify',
        biz_content: {
          certify_id: certify_id
        }.to_json
      }
      doc = comm_doc(addon)
      AlipaySignTools.sign!(doc)
      AlipayUrl + '?' + doc.to_a.map { |arr| arr[0].to_s + '=' + CGI.escape(arr[1]) }.join('&')
    end

    def ali_certify_query certify_id
      addon = {
        app_id:      '2017102009410309',
        method:      'alipay.user.certify.open.query',
        biz_content: { certify_id: certify_id }.to_json
      }
      doc = comm_doc(addon)
      AlipaySignTools.sign!(doc)
      AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)
    end

    # 20190731 弃用
    def zhima_certify_init param
      addon = {
        method: 'zhima.customer.certification.initialize',
        biz_content: {
          product_code: 'w1010100000000002978',
          transaction_id: param[:transaction_id],
          biz_code: 'SMART_FACE',
          identity_param: {
            identity_type: "CERT_INFO",
            cert_type: "IDENTITY_CARD",
            cert_name: param[:real_name],
            cert_no: param[:idcard_num]
          }.to_json
        }.to_json
      }
      doc = comm_doc(addon)
      AlipaySignTools.sign!(doc)
      AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)
    end

    # 20190731 弃用
    ZHIMA_CERTIFY_RETURN_URL = {
      allow_user:    'alipay://%s/get_code?user_id=%s&id=%s&', # 限制付款人
      user_common:   'alipay://%s/user/identify?user_id=%s&' # 用户通用认证
    }

    # 20190731 弃用
    def zhima_certify_url biz_no, mid, type
      addon = {
        # return_url:  "alipay://#{ MyEnv.config[:mch_domain] }/get_code?user_id=#{ curr_uid }&id=#{ mid }&",
        return_url:  format(ZHIMA_CERTIFY_RETURN_URL[type], MyEnv.config[:mch_domain], curr_uid, mid),
        method:      'zhima.customer.certification.certify',
        biz_content: { biz_no: biz_no }.to_json
      }
      doc = comm_doc(addon)
      AlipaySignTools.sign!(doc)
      AlipayUrl + '?' + doc.to_a.map { |arr| arr[0].to_s + '=' + CGI.escape(arr[1]) }.join('&')
    end

    # 20190731 弃用
    def zhima_certify_query biz_no
      addon = {
        method:      'zhima.customer.certification.query',
        biz_content: { biz_no: biz_no }.to_json
      }
      doc = comm_doc(addon)
      AlipaySignTools.sign!(doc)
      AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)
    end

  end
end
