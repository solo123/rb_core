# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class BankCard
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(self.class.name) }

    # "account_type": #账户类型，0 个人、1 企业，默认为0
    field :account_type, type: Integer, default: 0
    field :priority, type: Time, default: ->{ Time.current }  #时间戳的降序，决定优先级
    field :cmbc_bank, type: Boolean, default: false

    # default_scope { desc(:priority) }

    # attr_readonly :merchant_id
    belongs_to :merchant

    index merchant_id: 1, priority: -1

    def basic_info
      self
    end
  end
end

__END__
{
                "_id" => 232,
       "account_type" => 0,
        "contact_tel" => "15817329272",
         "owner_name" => "雷有民",
      "bank_sub_code" => "308584001627",
    "cyber_bank_code" => "308584000013",
        "account_num" => "6226097802559428",
           "province" => "广东",
               "urbn" => "深圳",
               "zone" => "福田",
     "bank_full_name" => "招商银行深圳深纺大厦支行",
          "cmbc_bank" => false,
           "priority" => 2018-09-13 10:24:01 UTC,
        "merchant_id" => "4647079549780673",
         "updated_at" => 2018-09-13 10:24:01 UTC,
         "created_at" => 2018-09-13 10:24:01 UTC
}
