#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    include OrderNotifyable

    # 公共
    field :pay_type, type: String
    field :nonce_str, type: String#, default: ->{ nonce_str } #与merchant_id组合后，只能使用一次

    field :mch_trade_id, type: String
    field :notify_url, type: String

    field :time_start, type: Time
    field :time_expire, type: Time

    field :device_info, type: String
    field :op_user_id, type: String
    field :body, type: String
    field :auth_code, type: String #micro特有

    field :total_fee, type: Integer #分

    # field :platform_settle_rate, type: Integer, default: 0 #定单必需记住当前的rate
    # field :platform_trade_fee, type: Integer, default: ->{ calc_trade_fee(total_fee,platform_settle_rate) }
    # field :platform_settle_fee, type: Integer, default: ->{ total_fee - platform_trade_fee }

    # field :tenant_settle_rate, type: Integer, default: 0 #定单必需记住当前的rate
    # field :tenant_trade_fee, type: Integer, default: ->{ calc_trade_fee(total_fee, tenant_settle_rate) }
    # field :tenant_settle_fee, type: Integer, default: ->{ total_fee - tenant_trade_fee }

    field :settle_rate, type: Integer, default: 0 #定单必需记住当前的rate
    field :trade_fee, type: Integer, default: ->{ calc_trade_fee(total_fee, settle_rate) }
    field :settle_fee, type: Integer, default: ->{ total_fee - trade_fee }

    field :refund_fee, type: Integer, default: 0
    #支付宝
    field :subject, type: String
    field :alipay_product_code, type: String
    field :quit_url, type: String
    field :disable_pay_channels, type: String
    field :enable_pay_channels, type: String
    field :buyer_id, type: String

    # 程序内部使用
    field :trade_state, type: Integer, default: -1 #success, fail
    field :trade_info, type: String

    # 转账支付使用
    field :actual_fee, type: Integer, default: 0

    # field :ch_trade_id, type: String
    field :out_trade_id, type: String

    field :data, type: Hash #用于缓存查询的结果。
    # alias_attribute :trade_id, :_id

    before_create do |s|
      # 20220108 冗余路由的speedy_account
      s[:speedy_account] = s.pay_route[:speedy_account] if s[:pay_type] != 'cashier.init' # 如果是收银台初始化的情况下，没有路由id，不做此处理
      # 20201119 冗余入驻的partner_mch_id
      s[:partner_mch_id] = s.merchant[:partner_mch_id]
      # 通联网关b2b情况下，不允许10块以下，因为是内扣单笔10块
      # app_raise :gateway_total_fee_err if s.gateway_pay? && s[:total_fee] <= 1000
      s[:level_code] = s.merchant.level_code
      s.merge!(s.pay_route&.slice(:settle_method, :manually_settle).to_h)
      # 20190712 add 分账支持客户传参，检查参数
      if s[:royalties].present?
        if s.pay_route[:is_out_fee]
          app_raise :royalties_err if s[:royalties].select{ |r| r[:is_originator] == true }.length != 0
        else
          app_raise :royalties_err if s[:royalties].select{ |r| r[:is_originator] == true }.length != 1
        end
        if s.pay_route[:is_out_fee]
          app_raise :royalties_err if s[:royalties].select{ |r| r[:is_trade_fee] == true }.length != 0
        else
          app_raise :royalties_err if s[:royalties].select{ |r| r[:is_trade_fee] == true }.length != 1
        end
        app_raise :royalty_fee_err if s[:royalties].inject(0){ |sum, r| sum + r[:royalty_fee] } != settle_fee
        # 20200304 add 先检查这些商户是否存在提现路由，目前只有中投分账支持传参
        mids = s[:royalties].map{ |r| r[:trans_in] }
        app_raise :royalties_trans_in_err if WithdrawRoute.enabled.where(:merchant_id.in => mids, withdraw_type: 3).distinct(:sub_mch_id).count != mids.count
      end
      # 20201204 add 支持交易前认款
      if s[:receives].present?
        # 检查认款明细金额总和
        app_raise :receive_fee_err if s[:receives].inject(0){ |sum, r| sum + r[:receive_fee] } != total_fee
      end
    end

    after_create do |s|
      # if s[:royalties].present? && s.pay_route[:royalty_params].present?
      #   # 20190712 add 分账支持客户传参
      #   royalties = []
      #   s[:royalties].each do |r|
      #     rp = s.pay_route[:royalty_params].select{ |rp| rp[:trans_in] == r[:trans_in] }.first
      #     next if rp.blank? # 如果路由中没有配这个trans_in，则不能加入royalty_params
      #     royalties << (r.slice(:trans_in, :royalty_fee, :is_originator, :is_trade_fee) + rp.slice('up_merid'))
      #   end
      #   royalties.each { |r| RoyaltyParam.create(r.merge(biz_id: s.id, source: 2)) }
      if s[:pay_type] != 'cashier.init' # 如果是收银台初始化的情况下，不需要处理这些
        if s[:royalties].present?
          # 20200304 add 分账改造，不需要支付路由配置royalty_params，从提现路由找上游商户号
          royalties = []
          # 目前只有中投分账支持传参
          mids = s[:royalties].map{ |r| r[:trans_in] }
          wrs = WithdrawRoute.enabled.where(:merchant_id.in => mids, withdraw_type: 3).all
          s[:royalties].each do |r|
            wr = wrs.select{ |w| w[:merchant_id] == r[:trans_in] }.first
            royalties << (r.symbolize_keys.slice(:trans_in, :royalty_fee, :is_originator, :is_trade_fee) + { up_merid: wr[:sub_mch_id] })
          end
          royalties.each { |r| RoyaltyParam.create(r.merge(biz_id: s.id, source: 2)) }
        elsif s.pay_route[:royalty_params].present?
          # 20190430 add 提前记好分账参数
          royalties = []
          total_royalty_fee = 0
          s.pay_route[:royalty_params].each do |r|
            next if r[:is_originator]
            royalty_fee = r[:is_percent] ? calc_trade_fee(total_fee, r[:royalty]) : r[:royalty]
            royalty_fee = royalty_fee - s.trade_fee if r[:is_trade_fee]
            app_raise :royalty_fee_err if royalty_fee < 0
            royalties << {
              trans_in: r[:trans_in],
              up_merid: r[:up_merid],
              royalty_fee: royalty_fee,
              is_trade_fee: r[:is_trade_fee]
            }
            total_royalty_fee += royalty_fee
          end
          app_raise :royalty_fee_err if settle_fee < total_royalty_fee # 不论是谁承担手续费，结算的钱不能小于分账出去的钱
          # 分账发起主要对象，一定是有且只有一个
          r = s.pay_route[:royalty_params].select{ |r| r[:is_originator] == true }.first
          if r.present?
            royalty_fee = r[:is_trade_fee] ? (settle_fee - total_royalty_fee) : (total_fee - total_royalty_fee)
            royalties << {
              trans_in: r[:trans_in],
              up_merid: r[:up_merid],
              royalty_fee: royalty_fee,
              is_originator: true,
              is_trade_fee: r[:is_trade_fee]
            }
          end
          # s[:royalties] = royalties
          royalties.each { |r| RoyaltyParam.create(r.merge(biz_id: s.id)) }
        end
      end
    end

    after_update do |s|
      if s.ecp_transfer? # 转账支付和其他支付方式不一样
        if s.try(:writeoff_state) # 如果是核销了，则把trade_order中writeoff_state字段也更新
          TradeOrder::Income::Ecp.where(biz_id: s.id).first.update(writeoff_state: writeoff_state)
        elsif actual_fee_changed? && actual_fee != 0
          s.order_notified('pay_order')
          to = TradeOrder::Income::Ecp.where(biz_id: s.id).first
          if to
            # writeoff_state 核销状态没有实时更新过去的，是否需要更新过去
            to.partial_update(s.slice(:actual_fee, :writeoff_state, :user_info, :out_trade_id).merge(trade_status: trade_state))
          else
            TradeOrder.pay_order_add(s)
          end
        end
      else
        if trade_state_changed? && trade_state == 0  #0交易成功, 5已撤销
          CurrentSummary.sum(s)
          # 立即添加余额
          speedy_account(s) if s[:speedy_account]
          # 添加今日在途
          DayBalanceIn.in_log(s)
          # 给java系统发送通知，让java来做一些后续的事情
          # if MyEnv.config[:stage] == 'development'
          #   resp = (HTTParty.get('http://47.115.160.92:38087/fxy/event/processEvent?&eventName=PayOrderNotified&payOrderId=' + id.to_s) rescue nil)
          #   puts resp
          # end
          # 发送通知
          s.order_notified('pay_order')
          # 20181212 add 冗余trade_order
          TradeOrder.pay_order_add(s)
          # 如果有预下单，要把预下单状态更新
          if pre_order.present?
            pre_order.update(pre_state: 0, succ_at: updated_at)
          end
          # 如果是赊销单
          if credit_order.present?
            # 不处理超出该笔核销单剩余金额的情况
            pr_info = pay_route.basic_info
            if pr_info[:is_out_fee]
              credit_order.settle_credit(settle_fee) if settle_fee <= credit_order.surplus_fee
            else
              credit_order.settle_credit(total_fee) if total_fee <= credit_order.surplus_fee
            end
          elsif s.try(:credit_order_ids).present?
            pr_info = pay_route.basic_info
            if pr_info[:is_out_fee]
              cos = CreditOrder.in(_id: credit_order_ids).all
              total_surplus_fee = cos.inject(0){ |sum, co| sum + co.surplus_fee }
              cos.each { |co| co.settle_credit(co.surplus_fee) } if settle_fee == total_surplus_fee
            else
              cos = CreditOrder.in(_id: credit_order_ids).all
              total_surplus_fee = cos.inject(0){ |sum, co| sum + co.surplus_fee }
              cos.each { |co| co.settle_credit(co.surplus_fee) } if total_fee == total_surplus_fee
            end
          end
          # 如果是简易账单
          if s.try(:single_order_ids).present?
            sos = SingleOrder.in(_id: s.try(:single_order_ids)).all
            sos.each { |so| so.update!(pay_status: true) }
          end
          # 如果是担保消费
          if s[:pay_type] == 'snb.balance' && s[:supplier_merchant_id].present?
            # 担保消费成功后，要将付款商户的钱转入担保账户
            doc = {
              platform_merchant_id: merchant[:platform_merchant_id],
              payer_merchant_id: s.merchant_id,
              payee_merchant_id: merchant.platform_merchant.dig(:snb_config, :guarant_id),
              payer_merchant_info: merchant.basic_info,
              payee_merchant_info: Merchant.find(merchant.platform_merchant.dig(:snb_config, :guarant_id)).basic_info,
              amount: total_fee,
              transfer_type: 'guarant_consume',
              voucher: id,
              remarks: 'guarant_consume',
              op_user_id: 1
            }
            tr = InternalTransfer.create!(doc)
            # 转出金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     50,
              amount:       -tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payer_merchant_id],
              account_type: 40
            )
            # 转入金额
            BalanceAccount.log(
              biz_id:       tr.id,
              biz_type:     50,
              amount:       tr.amount,
              trade_at:     tr.created_at,
              merchant_id:  tr[:payee_merchant_id],
              account_type: 40,
            )
            tr.update status: true
          end
          # 语音播报
          uids = MerchantUserBinding.where({ merchant_id: merchant_id }).pluck(:user_id)
          User::VoiceUser.in(_id: uids).each do |user|
            Job::PaySuccVoice.make_job!({
              sn: user.user_name.split('_')[1],
              voice_type: user.voice_type,
              total_fee: total_fee,
              pay_type: pay_type,
            })
          end
          # 20190717 add 给上游发送通知
          Job::PaySucc.make_job(mod: 1, biz_id: id)
        end
      end
    end

    def trade_state=(v)
      self[:trade_state] = v unless self[:trade_state] == 1 # 'REFUND'  => [1, '转入退款'],
    end

    TYPE_DESC = {
      'Ns::PayOrder::Wechat' => '微信官方',
      'Ns::PayOrder::Alipay' => '支付宝官方',
      'Ns::PayOrder::Ccb'    => '建行',
      'Ns::PayOrder::Cmbc'   => '民生',
      'Ns::PayOrder::Zf'     => '中付',
      'Ns::PayOrder::Ecp'    => '分销易',
      'Ns::PayOrder::Yz'     => '云卓',
      'Ns::PayOrder::Zt'     => '中投',
      'Ns::PayOrder::Ztfz'   => '中投分账',
      'Ns::PayOrder::Hicard' => '汇卡',
      'Ns::PayOrder::Ztfzout'   => '中投分账(外部)',
      'Ns::PayOrder::Tl'     => '通联',
      'Ns::PayOrder::Ddy'    => '大都云',
      'Ns::PayOrder::Snb'    => '苏宁',
    }

    PAY_TYPE = %w[
      cashier.init
      wechat.scan
      wechat.jsurl
      wechat.jsapi
      wechat.jsminipg
      wechat.wap
      wechat.app
      wechat.micro
      alipay.scan
      alipay.jsapi
      alipay.wap
      alipay.app
      alipay.micro
      unionpay.scan
      unionpay.micro
      quickpay.credit
      quickpay.deposit
      ecp.transfer
      bank_card.init
      bank_card.credit
      bank_card.deposit
      inward.collection
      gateway.b2b
      gateway.b2cdeposit
      gateway.b2ccredit
      snb.balance
      web.transfer
      wqf.h5
      wqf.app
    ]

    PAY_TYPE_DESC = {
      'cashier.init'    => '收银台初始化',
      'wechat.scan'     => '微信正扫',
      'wechat.jsurl'    => '微信公众号-跳转',
      'wechat.jsapi'    => '微信公众号',
      'wechat.jsminipg' => '微信小程序',
      'wechat.wap'      => '微信wap',
      'wechat.app'      => '微信app',
      'wechat.micro'    => '微信反扫',
      'alipay.scan'     => '支付宝正扫',
      'alipay.jsapi'    => '支付宝服务窗',
      'alipay.wap'      => '支付宝wap',
      'alipay.app'      => '支付宝app',
      'alipay.micro'    => '支付宝反扫',
      'unionpay.scan'   => '银联正扫',
      'unionpay.micro'  => '银联反扫',
      'quickpay.credit' => '信用卡快捷',
      'quickpay.deposit'=> '储蓄卡快捷',
      'ecp.transfer'    => '转账支付',
      'bank_card.init'  => '银行卡支付',
      'bank_card.credit' => '信用卡支付',
      'bank_card.deposit' => '储蓄卡支付',
      'bank.card.init'  => '银行卡支付',
      'bank.card.credit' => '信用卡支付',
      'bank.card.deposit' => '储蓄卡支付',
      'inward.collection' => '代收',
      'gateway.b2b' => '网关支付(b2b)',
      'gateway.b2cdeposit' => '网关支付(b2c储蓄卡)',
      'gateway.b2ccredit' => '网关支付(b2c信用卡)',
      'snb.balance'       => '余额支付',
      'web.transfer'      => '转账支付',
      'wqf.h5'            => '微企付H5',
      'wqf.app'           => '微企付APP',
    }

    SETTLE_STATUS = {
      nil => '未结算',
      1 => '多方结算',
      2 => '单方结算',
      3 => '已退款',
    }

    validates_format_of :notify_url, :with => HttpUrlRegexp, allow_nil: true
    validates_presence_of  :mch_trade_id, :merchant_id
    validates_inclusion_of :pay_type, in: PAY_TYPE
    validates_numericality_of :total_fee, only_integer: true

    belongs_to :merchant
    index({merchant_id: 1, nonce_str: 1}, unique: true) #nonce_str 限制只能使用一次
    index({merchant_id: 1, mch_trade_id: 1}, unique: true)
    index created_at: 1, trade_state: 1, merchant_id: 1

    index({ self_trade_id: 1 })

    belongs_to :credit_order
    belongs_to :pre_order, index: true
    belongs_to :pay_route, index: true
    has_many :responses
    has_many :refund_orders
    has_many :royalty_params, class_name: 'Ns::RoyaltyParam', foreign_key: :biz_id
    has_one :plastic_order
    # has_many :bills

    # def basic_info
    #   {
    #     trade_id:     id,
    #     merchant_id:  self[:merchant_id],
    #     mch_trade_id: self[:mch_trade_id]
    #   }
    # end

    # "business_short_name": #商户简称（商户信息中：merchants > business > short_name）
    # "corporate_full_name": #商户全称（商户信息中：merchants > corporate > full_name）
    as_json_filter methods: %i[merchant_info]
    def merchant_info
      merchant.basic_info
    end

    def platform_merchant_info
      platform_merchant_id.present? ? Merchant.find(platform_merchant_id).basic_info.rename_keys(TradeOrder::PlatformMerchantKeys) : {}
    end

    def parent_merchant_info
      merchant.parent.basic_info.rename_keys(TradeOrder::ParentMerchantKeys)
    end

    def speedy_account s
      BalanceAccount.log(
        biz_id:       s.id,
        biz_type:     1,
        amount:       s.total_fee,
        trade_at:     s.updated_at,
        merchant_id:  s[:merchant_id],
        account_type: 1,
      )
      BalanceAccount.log(
        biz_id:       s.id,
        biz_type:     2,
        amount:       -s[:trade_fee],
        trade_at:     s.updated_at,
        merchant_id:  s[:merchant_id],
        account_type: 1,
      )
    end

    # 是否是同步请求
    def sync_req
      self === PayOrder::Zt || self === PayOrder::Ztfz || self === PayOrder::Ztfzout || self === Cashier || self === Snb || self === Wqf
    end

    def wechat?
      PayOrder::Wechat === self
    end

    def alipay?
      PayOrder::Alipay === self
    end

    def pay_type_alipay?
      pay_type['alipay']
    end

    def pay_type_wechat?
      pay_type['wechat']
    end

    def unionpay?
      pay_type['unionpay']
    end

    def bank_card?
      pay_type['bank_card']
    end

    def scan_pay?
      pay_type['scan']
    end

    def micro_pay?
      pay_type['micro']
    end

    def jsapi_pay?
      pay_type['jsapi']
    end

    def jsurl_pay?
      pay_type['jsurl']
    end

    def wap_pay?
      pay_type['wap']
    end

    def jsminipg_pay?
      pay_type == 'wechat.jsminipg'
    end

    def app_pay?
      pay_type['app']
    end

    def gateway_pay?
      pay_type['gateway']
    end

    def web_transfer?
      pay_type['web.transfer']
    end

    def ecp_transfer?
      pay_type['ecp.transfer']
    end

    def snb_balance?
      pay_type['snb.balance']
    end

    def wqf?
      pay_type['wqf']
    end

    def quickpay?
      pay_type['quickpay']
    end

    def inward?
      pay_type['inward']
    end

    %i[pay pay_link pay_query pay_close pay_reverse refund refund_query writeoff quickpay_token].each do |sym|
      define_method(sym) { |opts = {}| _forward_for __method__, opts }
    end

    def transform_signed_for(m, opts)
      doc = __send__("doc_for_#{m}", opts).compact_blank
      TradeLog.log id, "pooul --> upstream #{m}:", doc
      pay_route.sign!(doc)
    end

    def comm_callback(m, opts)
      on_fail do |debug_doc|
        receivers.notify :http_comm_error, opts: {debug: debug_doc}
      end

      on_succeed do |http|
        doc = {
          resp_body:       http.response,
          pay_route_id:    self[:pay_route_id],
          refund_order_id: opts[:refund_order]&.id
        }.compact
        d = responses.create!(doc, Response::Constget(short_class_name).Constget(m))
        # d = responses.create(doc, k)
        _http_feed_back(d)
      rescue Mongo::Error::OperationFailure => e
        if e.message =~ /^E11000 duplicate key.+"(\w+)"/
          d = Response.find_by(sign: $1)
          _http_feed_back(d)
        else
          raise
        end
      end
    end

    def _http_feed_back(d)
      udoc = d.uniformed
      if receivers.empty?
        TradeLog.log id, "bg_job action: #{short_class_name} / response: #{d.class.name}", udoc
      else
        TradeLog.log id, "merchant <-- pooul response: #{d.class.name}", udoc
        receivers.notify opts: udoc
      end
    end

    def http_feed_back(d)
      udoc = d.uniformed
      TradeLog.log id, "merchant <-- pooul response: #{d.class.name}", udoc
      udoc
    end

  end
end

