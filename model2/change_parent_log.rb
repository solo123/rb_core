#frozen_string_literal: true

module Ns
  class ChangeParentLog
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:ChangeParentLog) }

    field :body, type: Array # 操作内容
    field :user_id, type: Integer # 提交者id
    field :status, type: Integer, default: 1 # 1 初始化 2 成功 3 异常

  end
end
