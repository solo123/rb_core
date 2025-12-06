# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Response #Response::Pay::Wechat(AliPay)
    class Wechat
      class RefundQuery
        def _uniformed
          h = Hash.default_hash
          #
          # {
          #   "_id" => 514,
          #   "_type" => "Ns::Response::Wechat::RefundQuery",
          #   "appid" => "wx26a0ffd6bfa99df7",
          #   "cash_fee" => "8",
          #   "created_at" => "2018-06-22T08:49:47.616+08:00",
          #   "mch_id" => "1322054701",
          #   "out_refund_no_0" => "5b2c452f01c91117b8935d42",
          #   "out_refund_no_1" => "5b2c47a501c91117b5935d40",
          #   "out_refund_no_2" => "5b2c479601c91117b8935d4e",
          #   "out_trade_no" => "5b2c44bd01c91117b8935d3f",
          #   "refund_account_0" => "REFUND_SOURCE_UNSETTLED_FUNDS",
          #   "refund_account_1" => "REFUND_SOURCE_UNSETTLED_FUNDS",
          #   "refund_account_2" => "REFUND_SOURCE_UNSETTLED_FUNDS",
          #   "refund_channel_0" => "ORIGINAL",
          #   "refund_channel_1" => "ORIGINAL",
          #   "refund_channel_2" => "ORIGINAL",
          #   "refund_count" => "3",
          #   "refund_fee" => 7,
          #   "refund_fee_0" => "4",
          #   "refund_fee_1" => "1",
          #   "refund_fee_2" => "2",
          #   "refund_id_0" => "50000507192018062205143665225",
          #   "refund_id_1" => "50000507192018062205143683521",
          #   "refund_id_2" => "50000507192018062205143731636",
          #   "refund_recv_accout_0" => "支付用户的零钱",
          #   "refund_recv_accout_1" => "支付用户的零钱",
          #   "refund_recv_accout_2" => "支付用户的零钱",
          #   "refund_status_0" => "SUCCESS",
          #   "refund_status_1" => "SUCCESS",
          #   "refund_status_2" => "SUCCESS",
          #   "refund_success_time_0" => "2018-06-22 08:39:15",
          #   "refund_success_time_1" => "2018-06-22 08:49:45",
          #   "refund_success_time_2" => "2018-06-22 08:49:30",
          #   "result_code" => "SUCCESS",
          #   "return_code" => "SUCCESS",
          #   "return_msg" => "OK",
          #   "sub_mch_id" => "1353760602",
          #   "total_fee" => 8,
          #   "transaction_id" => "4200000130201806225733577117",
          #   "updated_at" => "2018-06-22T08:49:47.616+08:00"
          # }

          as_json.each do |k, v|
            next unless k =~ /([^\d]+)_(\d+)$/
            h[$2][$1] = v
          end

          # 取消了mch_refund_id?
          dict = pay_order.refund_orders.dict 'mch_refund_id'

          #   "out_refund_no" => "5b2c452f01c91117b8935d42",
          #   "refund_account" => "REFUND_SOURCE_UNSETTLED_FUNDS",
          #   "refund_channel" => "ORIGINAL",
          #   "refund_fee" => "4",
          #   "refund_id" => "50000507192018062205143665225",
          #   "refund_recv_accout" => "支付用户的零钱",
          #   "refund_status" => "SUCCESS",
          #   "refund_success_time" => "2018-06-22 08:39:15"
          data = h.values.map do |d|
            d.symbolize_keys!
            status = RefundOrder::STATUS[d[:refund_status]]
            RefundOrder.find(d[:out_refund_no]).update refund_status: status
            # {
            #   refund_id:     d[:out_refund_no],
            #   mch_refund_id: dict[d[:out_refund_no].to_oid],
            #   refund_fee:    d[:refund_fee].to_i,
            #   refund_status:  status
            # }
          end
          ro = RefundOrder.find(self[:refund_order_id])
          # refund_data = {
          #   refund_id:     ro._id,
          #   mch_refund_id: ro.mch_refund_id,
          #   refund_fee:    ro.refund_fee,
          #   refund_status: ro.refund_status
          # }
          trade_state = data.length > 0 ? 'REFUND' : 'SUCCESS'
          comm_resp_info + trade_state_info(trade_state) + {refunds: ro.refund_data}
        end
      end

    end
  end
end
