# Mongo::Logger.logger.level = ::Logger::WARN
Mongoid.load!('config/mongoid.yml', Ns::CurrEnv) #相对于pwd

# MUST! change mongoid behaviors (before Models loaded)
module Mongoid::Relations
  class Metadata
    def validate?
      #relation.validation_default #default: true
      self[:validate].nil? ? (self[:validate] = false) : self[:validate]
    end

    def dependent
      if self[:relation].in? [Referenced::One, Referenced::Many]
        self[:dependent] ||= :destroy
      end
      self[:dependent]
    end
  end
end

# class Mongo::Index::View
#   def limit; -1; end
# end

# Mongo::Index::View.class_eval { public :limit }

module Mongoid::Clients::StorageOptions::ClassMethods
  def storage_options_defaults
    {
        collection: name.demodulize.collectionize.to_sym,
        client: :default
    }
  end
end

module Mongoid::Criteria::Modifiable
  def first_update_or_create!(attrs = {}, &block)
    # attrs = attrs.to_mg_dot
    first&.tap { |d| d.update! attrs } || create_document(:create!, attrs, &block)
  end
end

Addin = {

}
module Mongoid::Document
  def addin!(*insts)
    insts.compact.each do |e|
      k = case e
          when Ns::User
            :User
          else
            e.class.name.demodulize.to_sym
          end
      info = k.to_s.underscore + '_info'
      # id = k.to_s.underscore + '_id'
      # self[id] = e.id
      self[info] = Addin[k].present? && e.slice(*Addin[k]) || e  #must include my_db_tools
    end
    self
  end
end

class Mongoid::Criteria
  def field_only(key)
    only *Fl[key]
  end

  def inj_many!(*symbs)
    includes(*symbs).map do |obj|
      symbs.map { |s| obj[s.to_s + '_info'] = obj.send(s).to_a }
      obj
    end
  end

  def inj_info!(*symbs)
    q = try(:includes, *symbs) || self
    q.map do |obj|
      arr = symbs.map {|s| obj.try s}
      obj.addin! *arr.compact
    end
  end

  def splat_to_hash
    # JSON Yajl::Encoder.encode(self)
    Json self.to_json
  end

  def inj_rels!(curr_user)
    return self unless curr_user
    map do |obj|
      obj[:followed] = curr_user.followed?(obj[:followee_id])
      obj
    end
  end

  def params_where!(params, eq: [], reg: [])
    h = {}
    eq.each do |e|
      if e.is_a?(Hash)
        e.each { |k, v| h[v] = params[k] if params[k].present? }
      else
        h[e] = params[e] if params[e].present?
      end
    end

    reg.each do |e|
      if e.is_a?(Hash)
        e.each { |k, v| h[v] = /#{params[k]}/i if params[k].present? }
      else
        h[e] = /#{params[e]}/i if params[e].present?
      end
    end
    h.present? ? where!(h) : self
  end

  def where!(hash)
    @selector = where(hash).selector if hash.compact.present?
    self
  end

  def dict(k = :id, v)
    each_with_object({}) { |e, h| h[e[k]] = e[v] }
  end

  def params_date_range!(params, k = 'wdate')
    s = params[:start_on].present? ? params[:start_on].to_date : Date.current.beginning_of_month
    e = params[:end_on].present? ? params[:end_on].to_date : Date.current

    where!(k => s..e)
  end

  def params_time_range!(params, k = 'created_at')
    s = params[:start_on].present? ? params[:start_on].to_time : Time.current.beginning_of_month
    e = params[:end_on].present? ? (params[:end_on].to_date + 1).to_time - 1 : Time.current

    where!(k => s..e)
  end

end
