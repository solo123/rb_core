module Mongoid
  module MySoftDeleted
    extend ActiveSupport::Concern

    included do
      field :deleted_at, type: Time
      index({deleted_at: 1}, sparse: true)

      default_scope { self.exists(deleted_at: false) }
      scope :deleted, ->{ self.exists(deleted_at: true) }
    end

    def soft_delete
      # update_attribute :deleted_at, Time.current
      set deleted_at: Time.current
    end

    def soft_undelete
      # update_attribute :deleted_at, Time.current
      unset :deleted_at
    end

    module ClassMethods
      def soft_delete(_id = nil)
        unscoped.where({id: _id}.compact).set deleted_at: Time.current
      end

      def soft_undelete(_id = nil)
        unscoped.where({id: _id}.compact).unset :deleted_at
      end
    end

  end # end MySoftDeleted

  module MyDisabled
    extend ActiveSupport::Concern

    included do
      field :disabled_at, type: Time
      # index({disabled_at: 1}, sparse: true)

      # default_scope { self.exists(disabled_at: false) }
      scope :disabled, ->{ ne(disabled_at: nil) }
      scope :enabled, ->{ where(disabled_at: nil) }
    end

    def disable
      # update_attribute :disabled_at, Time.current
      set disabled_at: Time.current
      self
    end

    def enable
      # unset :disabled_at
      set disabled_at: nil
      self
    end
    
    def enabled?
      self[:disabled_at].nil?
    end
    
    def disabled?
      !enabled?
    end

    module ClassMethods
      def disable(_id = nil)
        unscoped.where({id: _id}.compact).set disabled_at: Time.current
      end

      def enable(_id = nil)
        unscoped.where({id: _id}.compact).set disabled_at: nil
      end
    end

  end #end MyDisabled
end
