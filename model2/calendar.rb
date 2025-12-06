# frozen_string_literal: true

module Ns
  class Calendar
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: ->{ AutoIncId.get_next('Ns::Calendar') }
    field :year, type: Integer # 年
    field :month, type: Integer # 月
    field :day, type: Integer # 日
    field :week_at, type: Integer # 周几
    field :work_day, type: Boolean # 是否工作日
    # field :yz_settle, type: Boolean # 云卓是否需要对账

  end
end

