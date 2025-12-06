# frozen_string_literal: true

module Ns
  class Response
    class Cmbc

      field :gateReturnCode
      field :gateReturnMessage

      STATUSES = {
        'R' => 'WAIT_BUYER_PAY',
        'S' => 'SUCCESS',
        'E' => 'FAIL'
      }

      before_create do |s|
        next unless resp_body.present?
        data = resp_body.auto_parsed!
        if data[:gateReturnCode].blank?
          if s === PayOrderNotified
            doc = Json(pay_route.decrypt(data[:context]))
          else
            doc = Json(pay_route.decrypt(data[:businessContext]))
          end
          # s[:sign_ok] = pay_route.verify(doc)
          s[:sign_ok] = doc[:sign_ok]
          doc.merge!(Json(doc[:body]))
        else
          # gateReturnCode不为空，就是有错误
          doc = data
        end
        TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
        s.merge! doc
      end

      def po_update
        if bankTradeNo.present?
          pay_order.update(ch_trade_id: bankTradeNo)
        end
        if tradeStatus == 'S'
          pay_order.update(out_trade_id: centerSeqId)
          if centerInfo['openid']
            info = centerInfo.split('|')
            # pay_order.update(openid: info[0].split('=')[1])
            pay_order.update(bank_type: info[1].split('=')[1])
            # 反扫有sub_openid
            # pay_order.update(sub_openid: info[3].split('=')[1]) if info[3].present?
          else
            info = centerInfo.split('|')
            pay_order.update(buyer_logon_id: info[0].split('=')[1])
            pay_order.update(buyer_id: info[1].split('=')[1])
            fund_bill_list = Json(info.map{ |i| i.split('=') }.to_h['fund_bill_list'])[0]
            bank_type = fund_bill_list.has_key?(:fundType) ? fund_bill_list[:fundType] : fund_bill_list[:fundChannel]
            pay_order.update(bank_type: bank_type)
          end
        end
      end

      def err_msg
      end

      def uniformed

        if gateReturnCode
          # gateReturnCode存在，则说明有错
          { code: 600, msg: gateReturnMessage }
        else
          data = _uniformed&.compact

          if data.present? && data[:code] == 600
            return data
          end

          { code: 0, msg: err_msg, data: data }.compact
        end

      end

    end
  end
end
