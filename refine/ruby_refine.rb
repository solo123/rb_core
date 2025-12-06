#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

class Module
  def Constget(str)
    const_get str.to_s.classify, false
  end

  def auto_sub_class
    instance_eval {
      def const_missing(klass)
        const_set klass, Class.new(self) # 动态生成一个新的的的子类
      end
    }
  end
end

class Integer
  def to_yuan
    '%.2f' % (self.to_d / 100)
  end
end

class Symbol
  def to_const
    self.to_s.classify.constantize
  end
end

class BSON::ObjectId
  def as_json(*args)
    self.to_s
  end
end

class Time
  def as_json(*args)
    # (self.to_f * 1000).to_i
    self.to_i
  end

  def to_ymd_str
    strftime('%Y%m%d')
  end
end

class Date
  def to_ymd_str
    strftime('%Y%m%d')
  end
end

class NilClass
  # def [](*_args)
  #   nil
  # end
  #
  def success?
    false
  end

  def dig(*_args)
    nil
  end
end


class String
  alias frz freeze
  alias frzed? frozen?

  def xml?
    self['<xml>'] && self['</xml>']
  end

  def json?
    s = strip
    s.start_with?('{') && s.end_with?('}')
  end

  def qstr?
    self['=']
  end

  def auto_parsed!
    s = strip
    if s.json?
      Json(s)
    elsif s.xml?
      Hash.from_simple_xml(s)
    else
      Qstr(s)
    end
  end

  # def content_type
  #   xml? ? :xml : (json? ? :json : :form)
  # end

  def success?
    strip.casecmp? 'success'
  end

  def fail?
    strip.casecmp? 'fail'
  end

  def to_bool
    case self
      when 'true', 'yes', 'enable', '1' then true
      when 'false', 'no', 'disable', '0', '' then false
      else
        app_raise 'wrong case var'
    end
  end

  def to_oid
    BSON::ObjectId(self)
  end

  def true?
    downcase.in? %w[true yes 1]
  end

  def false?
    !true?
  end

  def to_const
    self.classify.constantize
  end

  def to_cent
    (self.to_d * 100).to_i
  end
end

# Addin = {
#     # Conversation: %i(content user_info)
# }

class Array
  def compact_blank
    reject { |v| v.blank? }
  end

  def compact_blank!
    delete_if { |v| v.blank? }
  end
end

class Hash
  def +(other)
    merge(other || {})
  end

  def platform_tenant_filter(delete_prefix: 'tenant_', blank_prefix: 'platform_')
    each_with_object({}) do |(k, v), h|
      k = +k.to_s
      unless k.in?(['platform_merchant_id', 'platform_partner_mch_id', 'platform_business_short_name', 'platform_corporate_full_name'])
        next if k.start_with?(delete_prefix)
        if k.start_with?(blank_prefix)
          k[blank_prefix] = ''
        end
      end
      h[k] = v
    end
  end

  def under_keys no_use = [:code, :message, :ChannelJnlNo]
    except(no_use).transform_keys { |k| k.to_s.underscore.to_sym }
  end

  def camel_keys
    transform_keys { |k| k.to_s.camelize.to_sym }
  end

  def rename_keys(dict)
    # each_with_object({}) { |(k, v), h| h[dict[k]&.to_sym || k] = v }
    transform_keys { |k| dict[k.to_sym]&.to_sym || k }
  end

  def self.default_arr
    new { |h, k| h[k] = []}
  end

  def self.default_hash
    new { |h, k| h[k] = {} }
  end

  def self.default_hash_0
    new { |h, k| h[k] = new(0) }
  end

  def self.default_0
    new(0)
    # new { |h, k| h[k] = 0 }
  end

  def to_mg_dot
    each_with_object({}) do |(k, v), h|
      v.is_a?(Hash) ? v.each { |k2, v2| h["#{k}.#{k2}"] = v2 } : (h[k] = v)
    end
  end

  def to_hash_doc
    each_with_object({}) do |(k, v), h|
      if k.to_s['.'].present?
        ks = k.to_s.split('.')
        h[ks[0].to_sym].present? ? (h[ks[0].to_sym][ks[1].to_sym] = v) : (h[ks[0].to_sym] = { ks[1].to_sym => v })
      else
        h[k] = v
      end
    end
  end

  def to_simple_xml(node = 'xml')
    content = each_with_object(+'') {|(k, v), str| str << "<#{k}>#{v}</#{k}>"}
    node.present? ? '<%s>%s</%s>' % [node, content, node] : content
  end

  def self.from_simple_xml(*_args)
    ext_hash = from_xml(*_args)
    # (ext_hash['root'] || ext_hash['xml']).symbolize_keys
    (ext_hash['root'] || ext_hash['xml'] || ext_hash).deep_symbolize_keys
  end

  def to_multi_xml root = true
    content = each_with_object(+'') {|(k, v), str| str << "<#{k}>#{v.is_a?(Hash) ? v.to_multi_xml(false) : v}</#{k}>"}
    node = '<?xml version="1.0" encoding="UTF-8"?>'
    root ? node + content : content
  end

  def to_qstr
    Rack::Utils.build_nested_query(self)
  end

  def self.from_qstr(qs)
    Rack::Utils.parse_nested_query(qs).symbolize_keys if qs.present?
  end

  def m_merge(*docs)
    # merge docs.each_with_object({}) {|d, hash| hash.merge! d}
    dup.m_merge!(*docs)
  end

  def m_merge!(*docs)
    docs.each_with_object(self) {|d, hash| hash.merge! d}
  end

  def compact_blank
    reject {|_, v| v.blank? }
  end

  def compact_blank!
    delete_if {|_, v| v.blank? }
  end

  def data_md5_sign!(share_key, key_name: 'key', sign_name: 'sign')
    self.tap do |e|
      e[:version] = '1.0'
      next unless e[:data].present?
      e[:data][:nonce_str] = nonce_str
      e[:sign_type] = 'md5'
      e[sign_name]  = e[:data].md5_signature(share_key, key_name: key_name)
    end
    self.symbolize_keys
  end

  def data_rsa_sign!
    if self[:data].present?
      doc = self.slice(:data).merge(nonce_str: nonce_str)
      self[:data] = JSON::JWT.new(doc).sign(Ns::POOUL_PRIVATE_KEY, :RS256).to_s
    end
    self
  end

  def md5_signature(share_key, key_name: 'key')
    digest_md5(to_signing_str +  "&#{key_name}=" + share_key)
  end

  def epos_hmac_sign(key)
    str = self.to_hmac_signing_str
    #puts "hmac str is #{str}"
    digest = OpenSSL::Digest.new('md5')
    hmac = OpenSSL::HMAC.hexdigest(digest, key, str)
  end

  def md5_sign_ok?(share_key, sign_name: 'sign', key_name: 'key')
    self[sign_name.to_sym]&.downcase == md5_signature(share_key, key_name: key_name)
  end

  # def sign_for!(merchant)
  #   doc = {version: '1.0', sign_type: 'md5'}
  #
  #   if self[:data].present?
  #     doc[:sign] = digest_md5(self[:data].to_signing_str + '&key=' + merchant.share_key)
  #   end
  #
  #   self.merge!(doc)
  # end


  def sign_by!(pay_route)
    pay_route.sign!(self)
  end

  def to_pooul_jwt
    JSON::JWT.new(self.merge nonce_str: nonce_str).sign(Ns::POOUL_JWT_RSA_KEYS[:private], :RS256).to_s
  end

  # def jwt_sign_by!(merchant)
  #   merchant.jwt_sign(self)
  # end

  # def jwt_design_by!(merchant)
  #   merchant.jwt_design!(self)
  # end

  # def with_comm_doc!(pay_route)
  #   pay_route.with_comm_doc!(self)
  #   self
  # end
  def to_hmac_signing_str
    stringify_keys.sort.map {|arr| arr[1]}.join
  end

  def to_signing_str(except: %w[sign signature], remove_blank: true)
    except = Array(except)
    stringify_keys.reject {|k, v| k.in?(except) || remove_blank && v.blank? }
      .sort.map {|arr| arr.join('=') }.join('&')
  end


  def to_params_str(except: %w(signature), remove_blank: true)
    except = Array(except)
    stringify_keys.reject {|k, v| k.in?(except) || remove_blank && v.blank? }
        .sort.map {|arr| arr.join('=') }.join('&')
  end

  def to_signing_str_hash(except: %w(sign signature), remove_blank: true)
    except = Array(except)
    stringify_keys.reject {|k, v| k.in?(except) || remove_blank && v.blank? }
        .sort.map {|arr| arr[0] == "req_package" ? "req_package=" + arr[1].to_json  : arr.join('=') }.join('&')
  end

  def to_signing_str_nanyue(except: %w(sign signature), remove_blank: true)
    except = Array(except)
    stringify_keys.reject {|k, v| k.in?(except) || remove_blank && v.blank? }
        .sort.map {|arr| arr[0] == "extra" ? "extra=" + arr[1].to_json  : arr.join('=') }.join('&')
  end


  # def addin(*insts)
  #   self.dup.addin! *insts
  # end

  # def addin!(*insts)
  #   insts.compact.each do |e|
  #     k = e.class.name.to_sym
  #     info = k.to_s.underscore + '_info'
  #     # id = k.to_s.underscore + '_id'
  #     # hash[id] = e.id
  #     self[info] = e.only *Addin[k]  #must include my_db_tools
  #   end
  #   self
  # end

  def warn(*dangerous_keys)
    t = keys.map(&:to_s) & dangerous_keys.map(&:to_s)
    app_raise format('dangerous_key: %s', t) if t.present?
    self
  end
end #end hash refine
