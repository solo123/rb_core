# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class UpstreamDailyBill
    include Mongoid::MyDbTools
    #include Mongoid::Timestamps

    # as_json_filter without:, with:
    field :_id, type: Integer, default: ->{ AutoIncId.get_next(:UpstreamDailyBill) }
    field :created_at, type: Time
    field :trade_at, type: Time
    field :w_date, type: Date
    index w_date: 1

    belongs_to :pay_order, index: true, inverse_of: nil
    belongs_to :refund_order, index: true, inverse_of: nil

    PO_FLIST = %i[
        created_at pay_type mch_trade_id op_user_id merchant_id sub_mch_id platform_merchant_id
        settle_rate trade_fee settle_fee
        body attach device_info bank_type fee_type openid buyer_id
        settle_method extend_data
      ]

    def self.pull(w_date = Date.yesterday)
      Wechat.download(w_date)
      Alipay.download(w_date)
      Tl.download(w_date)
      Gzjszx.download(w_date)
      # Ccb.download(w_date) # ccb的先不下载了，不准确，以我们自己的为准
      # Zf.download(w_date) # 中付的不下载，暂时没有提供接口
    end

    def self.make(w_date = Date.yesterday)
      Wechat.wirte_pooul_bill(w_date)
      Alipay.wirte_pooul_bill(w_date)
      Tl.wirte_pooul_bill(w_date)
      Gzjszx.wirte_bill(w_date)
      # Ccb.wirte_pooul_bill(w_date)
      Ccb.wirte_bill(w_date) # ccb的detail写入以我们自己的为准
      Cmbc.wirte_bill(w_date) # 小微的detail写入以我们自己的为准
      Zf.wirte_bill(w_date) # 中付的detail写入以我们自己的为准
      Zt.wirte_bill(w_date) # 中投的detail写入以我们自己的为准
      Hicard.wirte_bill(w_date) # 汇卡的detail写入以我们自己的为准
      PooulDailyBillSummary.make_bills(w_date)
    end

    def self.jl_pull(w_date = Date.yesterday)
      Jl.download(w_date)
    end

    def self.jl_make(w_date = Date.yesterday)
      Jl.wirte_pooul_bill(w_date)
      PooulDailyBillSummary.make_bills(w_date)
    end

    def self.yz_pull(w_date = Date.yesterday)
      Yz.download(w_date)
    end

    def self.yz_make(w_date = Date.yesterday)
      Yz.wirte_pooul_bill(w_date)
      PooulDailyBillSummary.make_bills(w_date)
    end

    def self.ztfz_pull(w_date = Date.yesterday)
      Ztfz.download(w_date)
    end

    def self.ztfz_make(w_date = Date.yesterday)
      Ztfz.wirte_pooul_bill(w_date)
    end

    def self.ztfzout_pull(w_date = Date.yesterday)
      Ztfzout.download(w_date)
    end

    def self.ztfzout_make(w_date = Date.yesterday)
      Ztfzout.wirte_pooul_bill(w_date)
    end

    # 大都云的对账单要11点以后，所以不能与官方的9:45放一起
    def self.ddy_pull(w_date = Date.yesterday)
      Ddy.download(w_date)
    end

    def self.ddy_make(w_date = Date.yesterday)
      Ddy.wirte_pooul_bill(w_date)
      PooulDailyBillSummary.make_bills(w_date)
    end

    # 苏宁的对账单在9点，所以不能与官方的9:45放一起
    def self.snb_make(w_date = Date.yesterday)
      Snb.wirte_bill(w_date)
      # PooulDailyBillSummary.make_bills(w_date) # 不用生成对账单，9:45一起生成
    end

    # def self.zt_pull(w_date = Date.yesterday)
    #   Zt.download(w_date)
    # end

    # def self.zt_make(w_date = Date.yesterday)
    #   Zt.wirte_pooul_bill(w_date)
    #   PooulDailyBillSummary.make_bills(w_date)
    # end

    class Wechat < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
      class Revoked < self; end
    end

    class Alipay < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Ccb < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Cmbc < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Zf < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Zt < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Yz < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Tl < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Ztfz < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Ztfzout < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Hicard < self
      class Success < self; end
      class Refund < self; end
    end

    class Jl < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Zhifu < self
      class Success < self; end
      class Refund < self; end
    end

    class Ddy < self
      class Success < self; end
    end

    class Gzjszx < self
      class Success < self; end
    end

    class Snb < self
      # auto_sub_class
      class Success < self; end
      class Refund < self; end
    end

    class Wqf < self
      # auto_sub_class
      class Success < self; end
      # class Refund < self; end
    end
  end
end
