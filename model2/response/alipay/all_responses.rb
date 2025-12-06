# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response
    class Alipay
      # micro支付：
      #{
      # "_id" => 2161,
      #   "total_fee" => 98,
      #   "_type" => "Ns::Response::Alipay::Pay",
      #   "pay_route_id" => 55,
      #   "pay_order_id" => BSON::ObjectId('5b5ec01601c911052d215c2a'),
      #   "created_at" => "2018-07-30T07:36:56.191Z",
      #   "sign_ok" => true,
      #   "code" => "10000",
      #   "msg" => "Success",
      #   "buyer_logon_id" => "ale***@pooul.cn",
      #   "buyer_pay_amount" => 98,
      #   "buyer_user_id" => "2088002053801335",
      #   "fund_bill_list" => [
      #   {
      #     "amount" => "0.98",
      #     "fund_channel" => "ALIPAYACCOUNT"
      #   }
      # ],
      #   "gmt_payment" => "2018-07-30 15:36:56",
      #   "invoice_amount" => 98,
      #   "point_amount" => 0,
      #   "receipt_amount" => 98,
      #   "out_trade_id" => "2018073021001004330505126238"
      # }
      # ------
      # precreate支付：
      # {
      #   "_id" => 2154,
      #   "total_fee" => 0,
      #   "_type" => "Ns::Response::Alipay::Pay",
      #   "pay_route_id" => 55,
      #   "pay_order_id" => BSON::ObjectId('5b5ebf6301c911052d215c21'),
      #   "created_at" => "2018-07-30T07:33:55.228Z",
      #   "sign_ok" => true,
      #   "code" => "10000",
      #   "msg" => "Success",
      #   "code_url" => "https://qr.alipay.com/bax00387jrp9nthybbkx00d5"
      # }
      class Pay
        def _uniformed
          data = {}
          if pay_order.micro_pay?
            po_data = { buyer_id: buyer_user_id, buyer_logon_id: buyer_logon_id }
            pay_order.update po_data
            pay_order.update out_trade_id: out_trade_id if out_trade_id?
            
            k = code == '10000' ? 'TRADE_SUCCESS' : 'WAIT_BUYER_PAY'
            data.merge!(trade_state_info k)
          else
            data.merge!(trade_state_info 'WAIT_BUYER_PAY')
          end
          comm_resp_info + data
        end
      end

      # {
      #              "_id" => 2138,
      #        "total_fee" => 0,
      #            "_type" => "Ns::Response::Alipay::PayClose",
      #     "pay_route_id" => 55,
      #     "pay_order_id" => BSON::ObjectId('5b5ebcc701c911035accbed1'),
      #       "created_at" => "2018-07-30T07:24:24.884Z",
      #          "sign_ok" => true,
      #             "code" => "10000",
      #              "msg" => "Success",
      #     "out_trade_id" => "2018073021001004330505219439"
      # }
      class PayClose
        def _uniformed
          trade_state_info('TRADE_CLOSED')
          nil
        end
      end

      #支付成功的通知
      # {
      #   "_id" => 2332,
      #   "_type" => "Ns::Response::Alipay::PayOrderNotified",
      #   "pay_route_id" => 55,
      #   "pay_order_id" => BSON::ObjectId('5b5ffb7301c91114ae0f7049'),
      #   "created_at" => "2018-07-31T06:02:28.690Z",
      #   "sign_ok" => true,
      #   "gmt_create" => "2018-07-31 14:02:27",
      #   "seller_email" => "pinkotea@qq.com",
      #   "subject" => "Alex Test Micro",
      #   "buyer_id" => "2088002053801335",
      #   "invoice_amount" => 52,
      #   "sign" => "7fb8bbbc88b53a2bfff863422fdb1ecijt",
      #   "fund_bill_list" => "[{\"amount\":\"0.52\",\"fundChannel\":\"PCREDIT\"}]",
      #   "notify_type" => "trade_status_sync",
      #   "trade_state" => "TRADE_SUCCESS",
      #   "receipt_amount" => 52,
      #   "buyer_pay_amount" => 52,
      #   "appid" => "2016101502183655",
      #   "seller_id" => "2088812982016205",
      #   "gmt_payment" => "2018-07-31 14:02:28",
      #   "notify_time" => "2018-07-31 14:02:28",
      #   "total_fee" => 52,
      #   "out_trade_id" => "2018073121001004330509026331",
      #   "auth_app_id" => "2017122701275211",
      #   "buyer_logon_id" => "ale***@pooul.cn",
      #   "point_amount" => 0
      # }
      #
      # 有退款的通知
      # {
      #                 "_id" => 2156,
      #           "total_fee" => 199,
      #               "_type" => "Ns::Response::Alipay::PayOrderNotified",
      #        "pay_route_id" => 55,
      #        "pay_order_id" => BSON::ObjectId('5b5ebf6301c911052d215c21'),
      #          "created_at" => "2018-07-30T07:34:43.604Z",
      #             "sign_ok" => true,
      #          "gmt_create" => "2018-07-30 15:34:13",
      #        "seller_email" => "pinkotea@qq.com",
      #         "gmt_payment" => "2018-07-30 15:34:17",
      #         "notify_time" => "2018-07-30 15:34:43",
      #             "subject" => "Alex Test alipay Scan",
      #          "gmt_refund" => "2018-07-30 15:34:42.991",
      #     "refund_order_id" => "5b5ebf9201c911052d215c24",
      #            "buyer_id" => "2088002053801335",
      #                "sign" => "4519a346632ca60c9d9bd04f67a9644ijt",
      #         "notify_type" => "trade_status_sync",
      #         "trade_state" => "TRADE_SUCCESS",
      #          "refund_fee" => 50,
      #        "out_trade_id" => "2018073021001004330505083995",
      #         "auth_app_id" => "2017122701275211",
      #      "buyer_logon_id" => "ale***@pooul.cn",
      #               "appid" => "2016101502183655",
      #           "seller_id" => "2088812982016205"
      # }
      class PayOrderNotified
        def _uniformed
          if refund_fee? #退款通知
            status = RefundOrder::STATUS['SUCCESS']
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update! refund_status: status
            # p ['refund notify set', status, ro.reload.refund_status]

            # data = {
            #   refund_id: self[:refund_order_id],
            #   refund_fee: self[:refund_fee],
            #   refund_status: status
            # }
            comm_resp_info + trade_state_info('REFUND') + {refunds: ro.refund_data}
          else #支付通知
            po_data = self.slice(:buyer_logon_id, :buyer_id)
            pay_order.update po_data
            pay_order.update out_trade_id: out_trade_id, bank_type: Json(self[:fund_bill_list]).first[:fundChannel]

            comm_resp_info + trade_state_info
          end
        end
      end

      # {
      #   "_id" => 2348,
      #   "_type" => "Ns::Response::Alipay::PayQuery",
      #   "pay_route_id" => 55,
      #   "pay_order_id" => BSON::ObjectId('5b5fc45e01c911147f0f705a'),
      #   "created_at" => "2018-07-31T06:41:26.558Z",
      #   "sign_ok" => true,
      #   "code" => "10000",
      #   "msg" => "Success",
      #   "buyer_logon_id" => "ale***@pooul.cn",
      #   "buyer_pay_amount" => 99,
      #   "buyer_user_id" => "2088002053801335",
      #   "fund_bill_list" => [
      #     {
      #       "amount" => "0.99",
      #       "fund_channel" => "ALIPAYACCOUNT"
      #     }
      #   ],
      #   "invoice_amount" => 99,
      #   "point_amount" => 0,
      #   "receipt_amount" => 99,
      #   "send_pay_date" => "2018-07-31 10:08:00",
      #   "total_fee" => 99,
      #   "out_trade_id" => "2018073121001004330508482685",
      #   "trade_state" => "TRADE_SUCCESS"
      # }
      class PayQuery
        def _uniformed
          po_data = self.slice(:buyer_logon_id, :buyer_id)
          pay_order.update po_data
          pay_order.update out_trade_id: out_trade_id, bank_type: self[:fund_bill_list].try(:first).try(:[], :fundChannel)

          comm_resp_info + trade_state_info
        end
      end

      # {
      #   "_id" => 2134,
      #   "total_fee" => 0,
      #   "_type" => "Ns::Response::Alipay::PayReverse",
      #   "pay_route_id" => 55,
      #   "pay_order_id" => BSON::ObjectId('5b5ebc5201c911035accbecd'),
      #   "created_at" => "2018-07-30T07:21:48.564Z",
      #   "sign_ok" => true,
      #   "code" => "10000",
      #   "msg" => "Success",
      #   "action" => "refund",
      #   "retry_flag" => "N",
      #   "out_trade_id" => "2018073021001004330505131063"
      # }
      class PayReverse
        def _uniformed
          k = self[:action] == 'refund' ? 'REFUND' : 'TRADE_CLOSED'
          trade_state_info(k)
          if k == 'REFUND'
            pay_order.inc refund_fee: pay_order[:total_fee]
            CurrentSummary.sum(pay_order, pay_order[:total_fee])
          end
          nil
        end
      end

      # {
      #   "_id" => 2322,
      #   "_type" => "Ns::Response::Alipay::Refund",
      #   "pay_route_id" => 55,
      #   "refund_order_id" => BSON::ObjectId('5b5fcc0601c911147f0f7064'),
      #   "pay_order_id" => BSON::ObjectId('5b5fcbca01c911147f0f7061'),
      #   "created_at" => "2018-07-31T02:40:07.623Z",
      #   "sign_ok" => true,
      #   "code" => "10000",
      #   "msg" => "Success",
      #   "buyer_logon_id" => "ale***@pooul.cn",
      #   "buyer_user_id" => "2088002053801335",
      #   "fund_change" => "Y",
      #   "gmt_refund_pay" => "2018-07-31 10:40:07",
      #   "refund_detail_item_list" => [
      #     {
      #       "amount" => "0.22",
      #       "fund_channel" => "PCREDIT"
      #     }
      #   ],
      #   "refund_fee" => 22,
      #   "send_back_fee" => 22,
      #   "out_trade_id" => "2018073121001004330508485531"
      # }
      class Refund
        def _uniformed
          status = RefundOrder::STATUS['PROCESSING']
          if refund_order.reload.refund_status == -1
            refund_order.update! refund_status: status
            # p ['refund set', status, refund_order.reload.refund_status]
          end

          trade_state_info('REFUND')
          pay_order.update refund_fee: refund_fee  #refund_fee是累计的退款。:send_back_fee是当次的退款。
          CurrentSummary.sum(pay_order, self[:send_back_fee])
          nil
        end
      end

      # {
      #   "_id" => 2324,
      #   "_type" => "Ns::Response::Alipay::RefundQuery",
      #   "pay_route_id" => 55,
      #   "refund_order_id" => "5b5ebb9f01c9110357ccbed0",
      #   "pay_order_id" => BSON::ObjectId('5b5ebb4a01c9110357ccbecd'),
      #   "created_at" => "2018-07-31T02:47:52.520Z",
      #   "sign_ok" => true,
      #   "code" => "10000",
      #   "msg" => "Success",
      #   "refund_fee" => 128,
      #   "total_fee" => 128,
      #   "out_trade_id" => "2018073021001004330504966710"
      # }
      class RefundQuery
        def _uniformed
          if refund_fee?
            status = RefundOrder::STATUS['SUCCESS']
            ro = RefundOrder.find(self[:refund_order_id])
            ro.update! refund_status: status
            # data = {
            #   refund_id:     self[:refund_order_id],
            #   mch_refund_id: ro.mch_refund_id,
            #   refund_fee:    self[:refund_fee],
            #   refund_status: status
            # }
            comm_resp_info + trade_state_info('REFUND') + {refunds: ro.refund_data}
          else
            ro = RefundOrder.find(self[:refund_order_id])
            # data = {
            #   refund_id:     self[:refund_order_id],
            #   mch_refund_id: ro.mch_refund_id,
            #   refund_fee:    ro.refund_fee,
            #   refund_status: ro.refund_status
            # }
            trade_state = ro.pay_order.trade_state == 0 ? 'TRADE_SUCCESS' : 'REFUND'
            comm_resp_info + trade_state_info(trade_state) + {refunds: ro.refund_data}
          end
        end
      end

    end
  end
end
