# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    class Alipay
      field :code, type: String
      field :msg, type: String
      field :sub_code, type: String
      field :sub_msg, type: String

      RENAME_DICT = {
        out_trade_no:   'pay_order_id',
        trade_no:       'out_trade_id',
        qr_code:        'code_url',
        notify_id:      'sign',
        total_amount:   'total_fee',
        refund_amount:  'refund_fee',
        out_request_no: 'refund_order_id',
        out_biz_no:     'refund_order_id',
        app_id:         'appid',
        open_id:        'openid',
        trade_status:   'trade_state'
      }
      B_LIST = %i[charset version]
      before_create do |s|
        next unless resp_body.present?
        doc = resp_body.auto_parsed!
        s[:sign_ok], resp_doc = pay_route.verify(doc)  #doc会发生变化，清空内容了。
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", resp_doc
        s.merge! resp_doc.rename_keys(RENAME_DICT).except(*B_LIST)
                   .each_with_object({}) { |(k, v), h|
                     h[k] = k =~ /(amount|fee)$/ && v.is_a?(String) && v.match?(/\.\d\d$/) ? (v.to_d * 100).to_i : v
                   }
      end

      # def total_amount=(v)
      #   self[:total_fee] = v.to_d * 100
      # end

      # query时，返回的，交易状态：
      # WAIT_BUYER_PAY（交易创建，等待买家付款）、
      # TRADE_CLOSED（未付款交易超时关闭，或支付完成后全额退款）、
      # TRADE_SUCCESS（交易支付成功）、
      # TRADE_FINISHED（交易结束，不可退款）

      def trade_state_info(k = 'TRADE_SUCCESS')
        t = trade_state #|| refund_status
        _trade_state_info(t || k)
      end

      def comm_ok?
        code == '10000'
      end
      alias biz_ok? comm_ok?

      def err_msg
        # sub_msg? ? "#{sub_code}, #{sub_msg}" : "#{code}, #{msg}"
        [code, msg, sub_code, sub_msg].compact_blank.join(',')
      end

      # def _uniformed
      #   self.as_document
      # end

      PENDING_CODES = %w[10003 20000]
      def uniformed
          return ErrMsg.get(:resp_sign_error) unless sign_ok?  #field :sign_ok

          if code?
            if code != '10000'
              if short_class_name == 'Pay'
                return {code: 610, msg: err_msg, data: comm_resp_info + trade_state_info('PAYERROR')} unless code.in? PENDING_CODES
              else
                # trade_state_info('PAYERROR') if code == '40004'
                return {code: 600, msg: err_msg}
              end
            end
          end

          data = _uniformed&.compact
          #review: 支付？查询？异步通知？。。。都要更改状态？
          # pay_order.update trade_state: data[:trade_state]
          {code: 0, msg: err_msg, data: data}.compact
      end

    end
  end
end

