# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module Qiniu
    # http://up.qiniu.com
    # 上传源站 HTTP 地址, 适用于服务器端上传
    # http://upload.qiniu.com
    # 上传 HTTP 加速地址, 适用于客户端上传
    # 如果是华东，写https://up.qbox.me正确
    QINIU_UPLOAD_HOST = 'http://up.qiniu.com'
    QINIU_RS_HOST     = 'http://rs.qiniu.com'
    QINIU_RSF_HOST    = 'http://rsf.qbox.me'
    QINIU_IOVIP_HOST  = 'http://iovip.qbox.me'
    QINIU_RSQ_HOST    = 'http://rs.qbox.me'

    CONF = {
        ak: 'mwy4ThDku0ltbD7Fxu6rSSK7KVlsiC-ieUo3S0ng',
        sk: 'n-bNDHn2pPHofRAGN3JsLTVeFnSlTX4hKr4mXnae'
    }

    BUCKETS = {
      'merchant-info' => 'qiniu.pooulcloud.cn',
      'pooul'         => 'mg.pooul.com'
    }

    module_function
    def url_safe(str)
      Base64.urlsafe_encode64 str
    end

    def hmac_sign(str, sk = CONF[:sk])
      url_safe OpenSSL::HMAC.digest('SHA1', sk, str)
    end

    # "Authorization": "QBox mwy4ThDku0ltbD7Fxu6rSSK7KVlsiC-ieUo3S0ng:jI2Mdon7IYY_NSFA7G-qTEaAL9I="
    def notify_verify_ok?(app)
      # app.get_header('Authorization').split(':').last == hmac_sign(app.env['REQUEST_URI'] + "\n" + app.get_body.to_s ) #application/x-www-form-urlencoded
      app.get_header('Authorization').split(':').last == hmac_sign(app.env['REQUEST_URI'] + "\n") #for application/json
    end

    def notify_verify_ok!(app)
      app_raise :qiniu_notify_verify_fail unless notify_verify_ok?(app)
    end

    def upload_token_with_cb(key: nil, cb_body:, cb_url:, expires_at: 10.days.since)
      bucket = MyEnv.config[:qiniu_bucket]
      put_policy = {
        scope:    key ? bucket + ':' + key : bucket,
        deadline: expires_at.to_i,
        # insertOnly: 0,
        callbackUrl:      cb_url,
        callbackBody:     cb_body.to_json,
        callbackBodyType: 'application/json'
      }
      {
        bucket:     bucket,
        key:        key,
        token:      _token(put_policy),
        expired_at: expires_at.to_i
      }.compact
    end

    def upload_token(bucket:, key: nil, expires_at: 300.days.since)
      put_policy = {
        scope:    key ? bucket + ':' + key : bucket,
        deadline: expires_at.to_i,
        # insertOnly: 0,
        callbackUrl: MyEnv.https_prefix + WEB_NOTIFY_PATH[:qiniu],
        callbackBody: {type: '$(x:type)', user_id: '$(x:user_id)'}.to_json,
        callbackBodyType: 'application/json'
      }
      {
        bucket: bucket,
        key: key,
        token: _token(put_policy),
        expired_at: expires_at.to_i
      }.compact
    end

    def _token(put_policy, ak = CONF[:ak])
      p = url_safe Json(put_policy)
      "#{ak}:#{hmac_sign p}:#{p}"
    end

    # def all_buckets_token(expires_at: 300.days.since)
    #   exp = expires_at.to_i
    #   h = {buckets: {}}
    #   BUCKETS.each do |bucket, url|
    #     put_policy = {
    #       scope:    bucket,
    #       deadline: exp,
    #       # insertOnly: 0,
    #       callbackUrl: 'http://evhc-api.themobiyun.com/autombcust/webapievhc/downPercheckPicUrlFrom7NiuPercheckAction.sxml',
    #       callbackBody: 'name=$(fname)&percheckId=$(x:percheckId)&perItemDetailName=$(x:perItemDetailName)'
    #     }
    #
    #     h[:buckets][bucket] = [_token(put_policy), bucket.to_s + '.themobiyun.com']
    #   end
    #   h[:expired_at] = exp
    #   h
    # end

    def down_token(url, e = 30.minutes.since)
      url << "?e=#{e.to_i}"
      url + "&token=#{CONF[:ak]}:#{hmac_sign url}"
    end

    def fetch_file(src:, bucket: 'avatars', key: nil)
      # src_url  = src #src['http'] ? src : $wx.cnf[:wx_download_url] % [$wx.access_token, src]
      host = 'http://iovip.qbox.me'
      path = '/fetch/%s/to/%s' % [url_safe(src), encode_entry_uri(bucket, key)]
      qbox_str = '%s:%s' % [CONF[:ak], hmac_sign(path + "\n")]
     HTTParty.post host + path,  headers: {authorization: 'QBox ' + qbox_str}
    end

    def encode_entry_uri(bucket, key)
      url_safe(key ? bucket + ':' + key.to_s : bucket)
    end

    def list_all(bucket = 'car-pics', limit = 1000)
      marker = ''
      arr = []
      begin
        path = '/list?bucket=%s&marker=%s&limit=%s' % [bucket, marker, limit]
        r = HTTParty.post QINIU_RSF_HOST + path, headers: {'Authorization' => qbox_token(path)}
        r['items'].each {|e| arr << e['key'] }
        marker = r['marker']
      end while marker.present?
      arr
    end

    def qbox_token(path, body = '')
      'QBox %s:%s' % [CONF[:ak], hmac_sign(path + "\n" + body)]
    end

    def batch_delete_files(bucket: 'car-pics', fns: [])
      deleted = not_deleted = 0
      fns.each_slice(100) do |keys|
        arr = []
        keys.each {|k| arr << encode_entry_uri(bucket, k.strip) }

        body = arr.map {|e| 'op=/delete/%s' % e }.join('&')
        path = '/batch'

        r = HTTParty.post QINIU_RS_HOST + path, headers: {'Authorization' => qbox_token(path, body)}, body: body
        r.each { |e| e['code'] == 200 ? deleted += 1 : not_deleted += 1 }
      end
      [deleted, not_deleted]
    end

    def fetch_metadata key
      key_str = "#{ MyEnv.config[:qiniu_bucket] }:#{ key }"
      url = QINIU_RSQ_HOST + '/stat/' + url_safe(key_str)
      content_type = 'application/x-www-form-urlencoded'
      url_parse = URI.parse(url)
      method = 'GET'
      str = "#{ method } #{ url_parse.path }\nHost: #{ url_parse.host }\nContent-Type: #{ content_type }\n\n"
      auth = 'Qiniu %s:%s' % [CONF[:ak], hmac_sign(str)]
      # 发出请求
      resp = HTTParty.get(url, headers: { 'Authorization' => auth, 'Content-Type' => 'application/x-www-form-urlencoded' })
      Json(resp.body)
    end

    class MyFile < StringIO
      def path;''; end
    end

    def upload_file(fn: nil, content: nil, bucket: 'carmodel-pics', key: 'jsa.txt')
      #todo: 以七牛的hash为文件名，便于排重。
      # _rk = new_key(file_name, prefix: prefix)
      io = fn.present? ? File.open(fn, 'r') : MyFile.new(content)
      body = {
          token: upload_token(bucket: bucket, key: key)[:token],
          # token: 'INl4R5plQtkAAoK8ZHskGA0LpJl0tgjH4kwu4rPI:40JLEQbOrSOc07h-vH4MOaWbiwM=:eyJzY29wZSI6ImNhci1waWNzIiwiZGVhZGxpbmUiOjE1MjQ2NjMyNjQsImluc2VydE9ubHkiOjAsImNhbGxiYWNrVXJsIjoiaHR0cDovLzIyMC4yNDguMTIuNTQ6ODA4OS9hdXRvbWJjdXN0L3dlYmFwaWV2aGMvZG93blBlcmNoZWNrUGljVXJsRnJvbTdOaXVQZXJjaGVja0FjdGlvbi5zeG1sIiwiY2FsbGJhY2tCb2R5IjoibmFtZT0kKGZuYW1lKSZwZXJjaGVja0lkPSQoeDpwZXJjaGVja0lkKSZwZXJJdGVtRGV0YWlsTmFtZT0kKHg6cGVySXRlbURldGFpbE5hbWUpIn0=',
          file: io,
          key: key.to_s
      }
      HTTMultiParty.post QINIU_UPLOAD_HOST, body: body#, headers:{'Content-Type' => 'multipart/form-data; boundary=------------------------7aa9c49f35d7c3fc'}
    ensure
      io.close if io.respond_to?(:close)
    end

  end
end
