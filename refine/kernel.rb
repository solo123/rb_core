#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Kernel
  private

  def app_raise(msg = 'app_err', ex_extra = {})
    if ex_extra.present?
      Ns::Debug.log(title: msg, **ex_extra)
    end
    raise Ns::AppErr.new(msg.to_s).tap { |e| e.ex_extra = ex_extra }
  end

  def app_abstract!
    raise Ns::AppErr, 'app_abstraction'
  end

  def ex_debug_info(e)
    {
      ex_name: e.class.name,
      ex_msg: e.message,
      lines: e.backtrace.first(30).reverse
    }
  end

  def req_debug_info(http)
    t = http.response_header
    {
      http_debug_id: http.req_id,
      # taget: http.req.method + ' ' + http.req.uri.to_s,
      http_status: t.http_status.to_s + ' ' + t.http_reason.to_s,
      # resp_body: http.response.strip,
      error: http.error,
      state: http.state
    }
  end

  def party_debug_info(res)
    req = res.request
    {
      target: req.http_method.name.demodulize + ' ' + req.uri.to_s,
      request_body: (req.raw_body rescue nil),
      code: res.code,
      msg: res.message,
      headers: res.headers,
      body: res.body
    }
  end

  def mac?
    RUBY_PLATFORM['darwin']
  end

  # def rapi_proxied?
  #   ENV['RAPI_PROXIED'].present?
  # end

  def digest_md5(str)
    # Digest('MD5').hexdigest str.to_s
    OpenSSL::Digest::MD5.hexdigest(str.to_s)
  end

  def digest_sha1(str)
    # Digest('MD5').hexdigest str.to_s
    OpenSSL::Digest::SHA1.hexdigest(str.to_s)
  end

  def digest_sha256(str)
    # Digest('MD5').hexdigest str.to_s
    OpenSSL::Digest::SHA256.hexdigest(str.to_s)
  end

  def nonce_str
    # SecureRandom.hex(16) #size=32
    BSON::ObjectId.new.to_s #size=24
  end
  alias uniq_inc_str nonce_str

  def nonce_str32
    SecureRandom.hex(16)
    # SecureRandom.alphanumeric(32)
  end

  # Generate a client nonce
  def make_nonce
    s = [Time.now.to_f, $$, SecureRandom.random_number(2**32)].join('/')
    digest_md5 s
  end

  def catch_retry(*es, count: 2)
    i = 0
    begin
      yield
    rescue => e
      es.any? {|eclass| eclass === e } && (i += 1) < count ? retry : raise
    end
  end

  # def gen_id
  #   base = rand(100000000).to_s
  #   salt = Time.now.to_s
  #   Zlib.crc32(base + salt).to_s(36)
  # end

  def Json(obj)
    # all-level symbolized
    String === obj ? MultiJson.load(obj, symbolize_keys: true) : MultiJson.dump(obj)
  end

  # def Bson(str)
  #   BSON::ObjectId.from_string str
  # end

  def Qstr(obj)
    if String === obj
      Hash.from_qstr(obj)
    elsif Hash === obj
     obj.to_qstr
    end
  end

  def Constget(str)
    ::Ns.const_get str.to_s.classify, false
  end

  def get_inst(model_name, id)
    Constget(model_name).find(id)
  end

  def map_run!
    ::Ns.constants.grep(/^Url/).each do |symb|
      if symb == :Url_Root
        map('/') { run Ns::Url_Root }
        next
      end
      s = symb[4..-1].split('_').map(&:underscore).join('/')
      map('/' + s) { run ::Ns.const_get(symb, false) }
    end
  end

  def sys_jwt_sign(doc)
    JSON::JWT.new(doc).sign(Ns::RsaKey.sys_key(:private_key), :RS256).to_s
  end

  def mgdb
    mgclient.database
  end

  def mgclient
    @_js_mgclient ||= Mongoid.models.first.mongo_client
  end

  def app_tmark(note = 'time used: ')
    a = Time.current.to_f
    r = yield
    used = (Time.current.to_f - a).round(4)
    puts  note + used.to_s
    r
  end

  def my_http(e_msg = 'http_request_error')
    ts = Time.current
    res = yield
    delta = Time.current - ts

    if delta > 0.5
      Ns::DebugSlow.create party_debug_info(res).merge(occured_at: ts.to_s, time_elapsed: delta)
    end

    if res.success?
      Json(res.body)
    else
      Ns::Debug.log(party_debug_info(res))
      app_raise(e_msg)
    end
  end

  public
  def short_class_name
    Module === self ? self.name.demodulize : self.class.name.demodulize
  end

  def _cent_to_yuan(k, v)
    k =~ /_fee$/i ? '%.2f' % (v.to_s.to_d / 100) : v.to_s
    # k =~ /_fee(_|$)/i ? ('%03d' % v.to_i).insert(-3, '.') : v.to_s
  end

  def calc_trade_fee(fee, rate)
    ((fee.to_i * rate.to_i).to_d / 10000).round(0).to_i
  end

end
