module Ns
  class RoyaltyParam
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:RoyaltyParam) }
    field :biz_id, type: BSON::ObjectId # 业务单号
    field :trans_in, type: String # 普尔商户号
    field :up_merid, type: String # 上游商户号
    field :royalty_fee, type: Integer # 分账金额
    field :is_originator, type: Boolean, default: false # 是否分账发起对象
    field :is_trade_fee, type: Boolean, default: false # 是否手续费承担方
    field :op_user_id, type: String # 操作员id
    field :source, type: Integer, default: 1 # 1. 支付路由，2. 支付请求参数，3. 手动添加
    field :status, type: Integer, default: 2 # 1. 初始化，2. 已结算

    index biz_id: 1

    belongs_to :pay_order, class_name: 'Ns::PayOrder', foreign_key: :biz_id

    as_json_filter methods: %i[trans_info]

    before_create do |s|
      s[:royalty_settle_fee] = s[:royalty_fee]
    end

    def trans_info
      Merchant.find(trans_in).basic_info
    end

    # 获取biz_id对应的分账信息
    def self.royalty_msg biz_id
      sleep(0.1) # 这里是主从的原因，不加会导致偶尔读不到分账参数
      royalties = []
      # 20220425 add 改成从主库读
      RoyaltyParam.with(read: { mode: 'primary' }) do |s|
        s.where(biz_id: biz_id).each do |r|
          next if r[:royalty_fee] == 0 # 0的就不用往上游发了
          if royalties.select{ |royalty| royalty[:up_merid] == r[:up_merid] }.first.present? # 已经有了同一个上游商户号，分账金额叠加
            royalties.map! do |royalty|
              if royalty[:up_merid] == r[:up_merid]
                royalty.slice(:is_originator, :up_merid).merge({ royalty_fee: (royalty[:royalty_fee] + r[:royalty_fee]) })
              else
                royalty
              end
            end
          else
            royalties << r.slice(:is_originator, :up_merid, :royalty_fee)
          end
        end
      end
      royalties
    end

  end
end
