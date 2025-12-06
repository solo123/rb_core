module Ns
  class Response
    class Ccb

      class Pay

        before_create do |s|
          next unless resp_body.present?
          doc = resp_body.auto_parsed!
          dicted_doc = {}
          if s.pay_order.micro_pay? # 反扫返回
            if doc[:ERRCODE] == ''
              dicted_doc[:sign_ok] = pay_route.verify(doc)
              dicted_doc[:success] = 'success'
            else
              dicted_doc[:success] = "pay_fail, #{ doc[:ERRMSG] }"
            end
          else
            resp = Json(HTTParty.get(doc[:PAYURL]).body) rescue {}
            if resp[:SUCCESS] == 'true'
              if s.pay_order.jsurl_pay?
                dicted_doc[:success] = 'success'
                dicted_doc[:pay_url] = URI::decode resp[:QRURL]
              elsif s.pay_order.jsminipg_pay? || s.pay_order.jsapi_pay? || s.pay_order.app_pay?
                if resp[:ERRCODE] == '000000'
                  dicted_doc[:success] = 'success'
                  dicted_doc.merge!(resp)
                else
                  dicted_doc[:success] = "pay_fail, #{ resp[:ERRMSG] }"
                end
              else
                dicted_doc[:success] = 'success'
                dicted_doc[:code_url] = URI::decode resp[:QRURL]
              end
            else
              dicted_doc[:success] = 'pay_fail'
              dicted_doc[:err_url] = doc[:PAYURL]
            end
          end

          TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
          s.merge! dicted_doc.merge(doc)
        end

        def _uniformed
          data = {}
          if success == 'success'
            if self[:package].present?
              if self.pay_order.pay_type.in? %w[wechat.jsapi wechat.jsminipg]
                pay_info = {
                  appId:     appId,
                  timeStamp: timeStamp,
                  nonceStr:  nonceStr,
                  package:   package,
                  signType:  signType,
                  paySign:   paySign
                }
                data.merge!(pay_info: pay_info.to_json)
              elsif pay_order.app_pay?
                pay_info        = {
                  appid:     appId,
                  partnerid: partnerid,
                  prepayid:  prepayid,
                  package:   package,
                  noncestr:  nonceStr,
                  timestamp: timeStamp,
                  sign:      paySign
                }
                data.merge!(pay_info: pay_info.to_json)
              end
            end
            if self[:RESULT] == 'Y'
              data.merge!(_trade_state_info('SUCCESS'))
            else
              data.merge!(_trade_state_info('WAIT_BUYER_PAY'))
            end
          else
            data.merge!(_trade_state_info('FAIL'))
          end
          comm_resp_info + data
        end
      end

      class PayQuery

        before_create do |s|
          next unless resp_body.present?
          dicted_doc = {}
          if s.pay_order.micro_pay? # 反扫查询
            doc = resp_body.auto_parsed!
            s[:sign_ok] = pay_route.verify(doc)
            dicted_doc = doc
          else
            doc = Hash.from_xml resp_body
            s[:resp_body] = s[:resp_body].to_s.encode('UTF-8', {:invalid => :replace, :undef => :replace, :replace => '?'})
            dicted_doc = doc['TX']
          end
          TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", dicted_doc
          s.merge! dicted_doc.merge({ success: 'success' })
        end

        def _uniformed
          if pay_order.micro_pay? # 反扫查询结果
            if self['ERRCODE'] == '' && self['RESULT'] == 'Y'
              # statuses = {
              #   'Y' => 'SUCCESS',
              #   'N' => 'FAIL',
              #   'U' => 'USERPAYING',
              #   'Q' => 'USERPAYING'
              # }
              data = _trade_state_info 'SUCCESS'
            else
              data = { trade_state: pay_order.trade_state, trade_info: pay_order.trade_info }
            end
          else
            # statuses = {
            #   '0' => 'FAIL',
            #   '1' => 'SUCCESS',
            #   '2' => 'USERPAYING',
            #   '3' => 'REFUND',
            #   '4' => 'REFUND',
            #   '5' => 'USERPAYING'
            # }
            if self['RETURN_CODE'] == '000000'
              if self['TX_INFO']['LIST']['ORDER_STATUS'] == '1'
                data = _trade_state_info 'SUCCESS'
              else
                data = { trade_state: pay_order.trade_state, trade_info: pay_order.trade_info }
              end
            else
              data = { trade_state: pay_order.trade_state, trade_info: pay_order.trade_info }
            end
          end
          comm_resp_info + data + { total_fee: pay_order.total_fee }
        end

      end

      class PayOrderNotified

        before_create do |s|
          next unless resp_body.present?
          doc = resp_body.auto_parsed!
          s[:sign_ok] = pay_route.verify(doc)
          TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
          s.merge! doc.merge({ sign: doc[:SIGN], success: (s[:sign_ok] ? 'success' : 'fail') })
        end

        def _uniformed
          statuses = {
            'Y' => 'SUCCESS',
            'N' => 'FAIL'
          }
          state = statuses[self['SUCCESS']]
          data = _trade_state_info state
          comm_resp_info + data + { total_fee: pay_order.total_fee }
        end

      end

      class PayReverse

        before_create do |s|
          doc = resp_body.auto_parsed!
          s[:sign_ok] = pay_route.verify(doc)
          TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc
          s.merge! doc.merge({ success: 'success' })
        end

        def _uniformed
          if self['ERRCODE'] == '' && self['RESULT'] == 'Y'
            # statuses = {
            #   'Y' => 'SUCCESS',
            #   'N' => 'FAIL',
            #   'U' => 'USERPAYING',
            # }
            data = _trade_state_info 'CLOSED'
            # comm_resp_info + data
            nil
          else
            { code: 600, msg: [self['ERRCODE'], self['ERRMSG']].join(', ') }
          end
        end

      end

      class Refund

        before_create do |s|
          next unless resp_body.present?
          doc = Hash.from_xml resp_body
          s[:resp_body] = s[:resp_body].to_s.encode('UTF-8', {:invalid => :replace, :undef => :replace, :replace => '?'})
          TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc['TX']
          s.merge! doc['TX'].merge({ success: 'success' })
        end

        def _uniformed
          if self['RETURN_CODE'] == '000000'
            send_back_fee = (self['TX_INFO']['AMOUNT'].to_d * 100).to_i
            status = RefundOrder::STATUS['PROCESSING']
            if refund_order.reload.refund_status == -1
              refund_order.update! refund_status: status
            end

            _trade_state_info('REFUND')
            pay_order.inc refund_fee: send_back_fee  #refund_fee是累计的退款。:send_back_fee是当次的退款。
            CurrentSummary.sum(pay_order, send_back_fee)
            nil
          else
            status = RefundOrder::STATUS['FAIL']
            refund_order.update! refund_status: status
            { code: 600, msg: [self['RETURN_CODE'], self['RETURN_MSG']].join(', ') }
          end
        end

      end

      class RefundQuery

        before_create do |s|
          next unless resp_body.present?
          doc = Hash.from_xml resp_body
          s[:resp_body] = s[:resp_body].to_s.encode('UTF-8', {:invalid => :replace, :undef => :replace, :replace => '?'})
          TradeLog.log s[:pay_order_id], "pooul <-- upstream response: #{self.class.name}", doc['TX']
          s.merge! doc['TX'].merge({ success: 'success' })
        end

        def _uniformed
          if self['RETURN_CODE'] == '000000'
            refund_ids = self['TX_INFO']['LIST'].is_a?(Hash) ? [self['TX_INFO']['LIST']['REFUND_CODE']] : self['TX_INFO']['LIST'].map { |element| element['REFUND_CODE'] }
            if self[:refund_order_id].to_s.in?(refund_ids)
              refund_fee = self['TX_INFO']['LIST'].is_a?(Hash) ? (self['TX_INFO']['LIST']['REFUNDEMENT_AMOUNT'].to_d * 100).to_i : self['TX_INFO']['LIST'].inject(0) { |result, element| result + (element['REFUNDEMENT_AMOUNT'].to_d * 100).to_i }
              status = RefundOrder::STATUS['SUCCESS']
              ro = RefundOrder.find(self[:refund_order_id].to_s)
              ro.update! refund_status: status
              # data = {
              #   refund_id:     self[:refund_order_id],
              #   mch_refund_id: ro.mch_refund_id,
              #   refund_fee:    ro.refund_fee,
              #   refund_status: status
              # }
              comm_resp_info + _trade_state_info('REFUND') + {refunds: ro.refund_data}
            else
              ro = RefundOrder.find(self[:refund_order_id].to_s)
              # data = {
              #   refund_id:     self[:refund_order_id],
              #   mch_refund_id: ro.mch_refund_id,
              #   refund_fee:    ro.refund_fee,
              #   refund_status: ro.refund_status
              # }
              comm_resp_info + _trade_state_info('REFUND') + {refunds: ro.refund_data}
            end
          else
            ro = RefundOrder.find(self[:refund_order_id].to_s)
            # data = {
            #   refund_id:     self[:refund_order_id],
            #   mch_refund_id: ro.mch_refund_id,
            #   refund_fee:    ro.refund_fee,
            #   refund_status: ro.refund_status
            # }
            comm_resp_info + _trade_state_info('SUCCESS') + {refunds: ro.refund_data}
          end
        end

      end

    end
  end
end
