#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Mongoid
  module MyDbTools
    extend ActiveSupport::Concern
    include Mongoid::Document
    include Mongoid::Attributes::Dynamic
    include EM::Deferrable

    AS_JSON_WITHOUT_DEFAULT = %w[
      password resp_body pay_route_id pay_order_id sign nonce_str sign_ok
    ]

    # included do
    #   # base.class_eval(&blk)
    # end

    # class_methods do
    #   # ClassMethods.module_eval(&blk) && base.extend ClassMethods
    #   def name
    #     s = super
    #     s['Ns::'] && s['Ns::'] = ''
    #     s
    #   end
    # end

    #symbole or string both ok!
    def slice(*fileds)
      # attributes.slice '_id', *fileds.map(&:to_s) #REVIEW: Date will covert to Time. json incorrect.
      as_json(only: fileds.flatten).symbolize_keys
    end

    def except(*fileds)
      as_json(except: fileds.flatten).symbolize_keys
    end

    def merge!(hash)
      hash.each {|k, v| self[k] = v}
      self
    end

    def merge(hash)
      as_json.merge(hash.transform_keys(&:to_s)).symbolize_keys
    end

    def dig(*symbls)
      symbls.inject(self) { |o, s| o[s].nil? ? break : o[s] }
    end

    def to_where
      self.class.where(id: id)
    end

    def mg_update(*args)
      to_where.update *args
      reload
    end

    def partial_update(opts)
      update opts.to_mg_dot
    end

    # def field_only(key)
    #   as_json(only: Fl[key.to_sym]).symbolize_keys
    # end

    def as_json(options = nil)
      super(options.presence || {except: AS_JSON_WITHOUT_DEFAULT}).compact#.symbolize_keys
    end

    def _fields_join(fields)
      s = self.as_document
      fields.each_with_object([]) do |f, arr|
        t = f.to_s.split('.')
        arr << s.dig(*t)
      end.join
    end

    #-----class methods
    module ClassMethods

      def expire_after(duration, field_name: 'created_at')
        index({field_name => 1}, expire_after_seconds: duration)
      end

      def upsert(doc)
        id = doc.delete(:id) || doc.delete(:_id)
        ts = Time.current
        where(id: id).find_one_and_update(
            {
                '$setOnInsert': {_id: id, created_at: ts},
                '$set': doc.compact.merge(updated_at: ts)
            },
            upsert: true,
            return_document: :after
        )
      end

      def of_date(w_date)
        where(w_date: w_date)
      end

      #root:,only:, except:, methods:, include:
      def as_json_filter(doc = {without: nil, with: nil, methods: nil, include: nil})
        with = Array(doc[:with]).map(&:to_s)
        without = Array(doc[:without]).map(&:to_s)
        filter_out = (AS_JSON_WITHOUT_DEFAULT + without - with).uniq
        my_options = {except: filter_out.presence, **doc.slice(:methods, :include)}.compact

        define_method :as_json, ->(options = nil) {
          super(options.presence || my_options.presence).compact#.symbolize_keys
        }
      end

      def index_ci_unique_sparse(*fields)
        fields.each {|s| index({s => 1}, unique: true, sparse: true, collation: { locale: 'en_US', strength: 2 }) }
      end

      def index_unique_sparse(*fields)
        fields.each {|s| index({s => 1}, unique: true, sparse: true) }
      end

      def index_unique(*fields)
        fields.each {|s| index({s => 1}, unique: true) }
      end

      def record_created_ip!(field = :created_ip)
        attr_readonly :created_ip
        # before_create {|s| s[field] ||= AppMain.user_ip }
      end

      def updatable_only_blank(*fields)
        before_update do |s|
          c = s.changed & fields.map(&:to_s)
          c.each do |f|
            old = s.changes[f][0]
            old.present? && (s[f] = old)
          end
        end
      end
    end

  end
end

__END__
  alias #{name}  #{original}
          alias #{name}= #{original}=
          alias #{name}? #{original}?
          alias #{name}_change   #{original}_change
          alias #{name}_changed? #{original}_changed?
          alias reset_#{name}!   reset_#{original}!
          alias reset_#{name}_to_default!   reset_#{original}_to_default!
          alias #{name}_was      #{original}_was
          alias #{name}_will_change! #{original}_will_change!
          alias #{name}_before_type_cast #{original}_before_type_cast
