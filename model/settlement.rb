# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Settlement
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    ELK_EXCEPT_LIST = %i(_id _type created_at updated_at)
    ELK_PRG         = 'settle_result'

    # field :_id, type: String# pay_type的前缀, default: -> { AutoIncId.get_next(:Settlement) }
    field :ch_trade_ids, type: Array, default: []
    field :amount, type: Integer, default: 0 #总金额为分，超过5000
    field :status, type: String, default: 'new' # peding|success|fail
    field :orig_doc, type: Hash#, default: {}
    field :settle_name, type: String
    field :s_date, type: Date, default: ->{ Date.current }

    index s_date: 1, status: 1
    index pay_route_id: 1, settle_name: 1#, status: 1

    belongs_to :pay_route#, counter_cache: true

    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    def set_t0_status(status: 'success', debug_doc: {}) # success|fail|timeout
      update status: status, orig_doc: debug_doc
      t = self.except(ELK_EXCEPT_LIST)
      BizEvent.send(t, prg: ELK_PRG)
    end

    def self.queue_add(pay_order)
      k = pay_order.short_class_name
      sname = k + '_' + pay_order.pay_type.split('.').first
      r = self.where(
        s_date: Date.current,
        status: 'new',
        settle_name: sname,
        pay_route_id: pay_order[:pay_route_id]
      ).find_one_and_update(
        {
            :$setOnInsert => {
              _type:      self.Constget(k).name,
              created_at: Time.current,
              s_date:     Date.current
            },
            :$addToSet => {ch_trade_ids: pay_order.ch_trade_id},
            :$inc      => {amount: pay_order.total_fee}
        },
        upsert: true,
        return_document: :after
      )
      r.try_commit_d0 unless r.amount < Bjrcb::AMOUNT_LEVEL
    end

  end
end
