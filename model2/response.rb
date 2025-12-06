# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    include Mongoid::MyDbTools
    include Mongoid::Timestamps::Created

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:Response) }

    field :resp_body, type: String
    field :sign_ok, type: Boolean  # use sign_ok? check
    field :sign, type: String #note: 用于去重复
    field :total_fee, type: Integer#, default: 0
    field :out_trade_id, type: String
    field :trade_state, type: String
    field :refund_fee, type: Integer#, default: 0


    belongs_to :pay_route, inverse_of: nil
    belongs_to :pay_order, index: true

    index({refund_order_id: 1}, sparse: true)
    index_unique_sparse :sign  #review: 用于去重，防止同一单，多次通知。

    after_create do |s|
      unless s.sign_ok?
        Debug.log title: 'response_sign_fail', kname: s.class.name, rid: s.id
      end
    end

    def wechat?
      Response::Wechat === self
    end

    def alipay?
      Response::Alipay === self
    end

    # TRADE_STATE = {
    #   'SUCCESS'     => [0, '交易成功'],
    #   'REFUND'      => [1, '转入退款'],
    #   'NOTPAY'      => [2, '未支付'],
    #   'CLOSED'      => [3, '已关闭'],
    #   'REVERSE'     => [4, '已冲正'],
    #   'REVOKED'     => [5, '已撤销'],
    #
    #   'USERPAYING'  => [6, '支付中'],
    #   'SYSTEMERROR' => [6, '系统超时'],
    #   'BANKERROR'   => [6, '系统超时'],
    #
    #   'PAYERROR'    => [7, '支付失败'],
    #   'FAIL'        => [7, '支付失败'],
    #
    #   'INIT'        => [8, '订单初始化']
    # }

    TRADE_STATE = {
      'INIT'           => -1,
      'TRADE_SUCCESS'  => 0,
      '交易'            => 0,
      'SUCCESS'        => 0,
      'REFUND'         => 1,
      'REVOKED'        => 1,
      '退款'            => 1,
      'NOTPAY'         => 2,
      'TRADE_CLOSED'   => 3,
      'CLOSED'         => 3,
      'CANCEL'         => 3,
      'TRADE_FINISHED' => 4,
      'FINISHED'       => 4,
      'PAYERROR'       => 5,
      'FAIL'           => 5,
      'PROCESSING'     => 6,
      'PAY_WAIT'       => 6,
      'WAIT_BUYER_PAY' => 6,
      'USERPAYING'     => 6
    }

    TRADE_DESC = {
      0 => '支付成功',
      1 => '已申请退款',
      2 => '未支付',
      3 => '已关闭',
      4 => '支付完结',
      5 => '支付失败',
      6 => '支付中',
      7 => '部分付款',
      8 => '超额付款'
    }

    RESPONSE_LIST = [
      :bank_type,
      # :cash_fee,
      :code_url,
      :pay_url,
      :fee_type,
      :pre_order_id,
      :out_trade_id,
      # :prepay_id,
      :sub_is_subscribe,
      :sub_openid,
      :openid,
      :buyer_id,
      :buyer_logon_id,
      :total_fee,
    ]

    PAY_ORDER_LIST = [
      :_id,
      :attach,
      :body,
      :total_fee,
      :trade_fee,
      :settle_fee,
      :time_expire,
      # :device_info,
      :mch_trade_id,
      :merchant_id,
      :op_device_id,
      # :op_user_id,
      :pay_type,
      :actual_fee,
      :writeoff_state,
      # :store_id,
      :platform_merchant_id,
      :redirect_type,
      :redirect_path,
      :updated_at,
    ]

    NOTIFIED_LIST = [
      :trade_state,
      # :trade_info,
      :partner_mch_id,
    ]

    def comm_resp_info
      slice(*RESPONSE_LIST) + pay_order.slice(*PAY_ORDER_LIST).rename_keys(_id: 'trade_id')
    end

    def _trade_state_info(k)
      if status = TRADE_STATE[k]
        pay_order.reload.update trade_state: status
        st = pay_order.trade_state
        {trade_state: st, trade_info: "#{TRADE_DESC[st]}, #{err_msg}"}.tap {|d| pay_order.update d} # trade_state_desc: 对当前查询订单状态的描述和下一步操作的指引
      else
        app_raise 'unknown_trade_state_' + k.to_s
      end
    end

    class Wechat < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end
      class PayClose < self; end
      class PayReverse < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end

      class RefundQuery < self; end

      class RefundOrderNotified < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
    end

    class Alipay < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end
      class PayClose < self; end
      class PayReverse < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end

      class RefundQuery < self; end

      class RefundOrderNotified < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
    end

    class Ccb < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end
      class PayReverse < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end

      class RefundQuery < self; end
    end

    class Cmbc < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Zf < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Ecp < self
      class Pay < self; end
      class PayClose < self; end
      class Writeoff < self; end
    end

    class Zt < self
      class QuickpayToken < self; end
      class Pay < self; end
      class PayClose < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end

      class RefundOrderNotified < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
    end

    class Yz < self
      class Pay < self; end
      class PayReverse < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
      class RefundOrderNotified < self;
        belongs_to :refund_order, inverse_of: 'responses'
      end
    end

    class Tl < self
      class Pay < self; end
      class PayReverse < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Ztfz < self
      class QuickpayToken < self; end
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Ztfzout < self
      class QuickpayToken < self; end
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Hicard < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Ddy < self
      class Pay < self; end
      class PayQuery < self; end
    end

    class Gzjszx < self
      class Pay < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundOrderNotified < self;
        belongs_to :refund_order, inverse_of: 'responses'
      end
    end

    class Jl < self
      class Pay < self; end
      class PayClose < self; end
      class PayReverse < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Zhifu < self
      class Pay < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end

      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Snb < self
      class Pay < self; end
      class PayQuery < self; end
      class Refund < self
        belongs_to :refund_order, inverse_of: 'responses'
      end
      class RefundQuery < self; end
    end

    class Wqf < self
      class Pay < self; end
      class PayLink < self; end
      class PayQuery < self; end
      class PayOrderNotified < self; end
      class PayClose < self; end
    end

  end
end
