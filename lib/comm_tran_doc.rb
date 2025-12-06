#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module CommTranDoc
    def resp_translate(rec)
      pay_order = rec.pay_order
      orig_doc = rec[:orig_doc].symbolize_keys
      type = case rec
               when Ns::PayQuery
                 'query'
               when Ns::PayResponse
                 'pay'
               when Ns::PayNotify
                 'notify'
             end
      doc = _translate(orig_doc, type, pay_order)
      data = doc[:data] || {}
      # if type == 'pay' && resp.pay_order.pay_type.in?(%w(wechat.scan wechat.jsapi  wechat.jsurl alipay.scan,alipay.jsapi, qq.scan,qq.jsapi))
      if data[:total_fee].present?
        data[:total_fee] = data[:total_fee].to_i
      end
      # data[:time_end] ||= r[:time_end] && r[:time_end].to_time.to_i
      list = %i[attach op_user_id store_id op_device_id pay_type merchant_id mch_trade_id]
      data.merge!(
          # nonce_str: nonce_str,
          trade_id: pay_order.id,
      ).merge!(pay_order.slice(*list)).compact!
      data.extract!(:sign, :nonce_str, :nonce, :status)
      if data[:ch_trade_id].present?
        pay_order.update data: data, ch_trade_id: data[:ch_trade_id]
      end
      if pay_order.settle_tag
        data.merge!(settle_tag: pay_order.settle_tag)
      end
      if data[:trade_state].present?
        if data[:trade_state] == 0 && pay_order.trade_state != 0
          #puts "data is set into redis"
          #puts "trade_state is present and trade state is #{data[:trade_state]}, type is #{type}"
          pay_order.set_limit
        end
        pay_order.set_status data[:trade_state]


      end
      #puts "pay reg is #{orig_doc}"
      doc.merge!(debug_doc: orig_doc)
    end


    def sms_translate(rec)
       orig = rec.symbolize_keys
       #puts "sms reg is #{orig}"
       if orig[:respCode] == '0000'
         doc = {:code => 0, :msg => "success"}
       else
         doc = {:code => 1, :msg => orig[:respMsg]}
       end
       data = {:send_time => orig[:txnTime]}
       doc.merge!(data: data)
       doc.merge!(debug_doc:rec)
    end
  end
end
