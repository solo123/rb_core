# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    class Wechat
      field :return_code, type: String
      field :return_msg, type: String

      field :result_code, type: String
      field :err_code, type: String
      field :err_code_des, type: String

      field :refund_status, type: String
      field :trade_state_desc, type: String

      # field :transaction_id, type: String
      # SUCCESS—支付成功
      # REFUND—转入退款
      # NOTPAY—未支付
      # CLOSED—已关闭
      # REVOKED—已撤销（刷卡支付）
      # USERPAYING--用户支付中
      # PAYERROR--支付失败(其他原因，如银行返回失败)
      # field :trade_state, type: String  #pay_order中的trade_state为整数。

      field :debug, type: Hash
      field :cash_fee, type: Integer

      RENAME_DICT = {
        out_trade_no: 'pay_order_id',
        out_refund_no: 'refund_order_id',
        transaction_id: 'out_trade_id',
        # appid: 'app_id',
        # openid: 'open_id'
      }
      B_LIST = %i[nonce_str]  #sign用于消除重复通知
      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        s[:sign_ok] = pay_route.sign_ok?(doc)
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc.rename_keys(RENAME_DICT).except(*B_LIST)
      end

      def err_msg
        # "#{err_code}, #{err_code_des}" if err_code?
        [trade_state_desc, return_code, return_msg, err_code, err_code_des].compact_blank.join(',')
      end

      PENDING_CODES = %w[USERPAYING SYSTEMERROR BANKERROR]
      def trade_state_info(k = 'SUCCESS')
        t = trade_state #|| refund_status
        t ||= k if result_code.success?
        t ||= err_code if err_code.in? PENDING_CODES
        _trade_state_info(t || k || 'PAYERROR')
      end

      # def resp_sign_ok?
      #   # orig_doc[:sign] == digest_md5(orig_doc.to_signing_str + "&key=#{pay_route.sp_key}")
      #   pay_route.sign_ok?(orig_doc)
      # end

      def comm_ok?
        return_code.success?
      end

      FLIST = %i[sub_appid]
      def biz_ok?
        return false unless comm_ok?
        # 即使 micro_pay? 也是适用的。
        # review 额外三个状态？
        # result_code.success? or pay_order.micro_pay? and err_code.in?(PENDING_CODES) ? true : false
        result_code.success? or refund_status.success? or err_code.in?(PENDING_CODES) ? true : false
      end

      def trade_ok?
        retrun false unless biz_ok?
        trade_state? ? trade_state.success? : true
      end

      def uniformed
        # doc = proc do
        #   next {code: 600, msg: err_msg} unless comm_ok?
        #   next {code: 610, msg: err_msg} unless biz_ok?
        #   next ErrMsg.get(:resp_sign_error) unless sign_ok?  #field :sign_ok
        #
        #   data = _uniformed&.compact
        #   #review: 支付？查询？异步通知？。。。都要更改状态？
        #   # pay_order.update trade_state: data[:trade_state]
        #   {code: 0, msg: err_msg, data: data}.compact
        # end.call
        # doc

        if short_class_name != 'RefundQuery' # 20181220 退款查询的时候都返回 code: 0
          unless biz_ok?
            if short_class_name == 'Pay'
              return {code: 610, msg: err_msg, data: comm_resp_info + trade_state_info('PAYERROR')}
            else
              return {code: 600, msg: err_msg}
            end
          end

          return ErrMsg.get(:resp_sign_error) unless sign_ok?
        end

        data = _uniformed&.compact
        #review: 支付？查询？异步通知？。。。都要更改状态？
        # pay_order.update trade_state: data[:trade_state]
        {code: 0, msg: err_msg, data: data}.compact

      end
    end
  end
end

