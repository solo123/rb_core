# frozen_string_literal: true

module Ns
  class PayOrder
    class Snb < self

      # 苏宁余额支付

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        snb.balance
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      def _forward_for(m, opts)
        begin
          body = transform_signed_for(m, opts)
          transCode = body[:transCode]
          platform_merchant = merchant.platform_merchant
          url = merchant.platform_merchant[:snb_config][:url] + transCode
          headers = {
            'charset' => 'UTF-8',
            'Content-Type' => 'application/x-www-form-urlencoded',
            'version' => '1.0',
            'appCode' => platform_merchant[:snb_config][:app_code],
          }
          response = HTTParty.post(url, body: body, headers: headers, verify: true, timeout: 40, p12: File.read(P12_FILE % platform_merchant.id), p12_password: platform_merchant.snb_config[:p12_pwd])
          doc = {
            resp_body:       response.body,
            pay_route_id:    self[:pay_route_id],
            refund_order_id: opts[:refund_order]&.id
          }.compact
          d = responses.create!(doc, Response::Constget(short_class_name).Constget(m))
          http_feed_back(d)
        rescue Mongo::Error::OperationFailure => e
          if e.message =~ /^E11000 duplicate key.+"(\w+)"/
            d = Response.find_by(sign: $1)
            http_feed_back(d)
          else
            raise
          end
        end
      end

      def doc_for_pay(opts)
        # 检查下本次余额够不够
        app_raise :supplier_merchant_id_err if self[:supplier_merchant_id] == self[:merchant_id]
        app_raise :balance_not_enough if merchant.balance(40) < total_fee
        platform_merchant = merchant.platform_merchant
        supplier_merchant = Merchant.find(self[:supplier_merchant_id])
        now = Time.current
        self_trade_id = platform_merchant[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5)
        self.update(self_trade_id: self_trade_id)
        payload = {
          transCode: 'snb.steward.guarantee.consumption',
          channel_serial_no: self_trade_id,
          merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
          payAcctNbr: merchant.dig(:snb_info, :acctNbr), # 买家账号
          rcvAcctNbr: supplier_merchant.dig(:snb_info, :acctNbr), # 卖家账号
          transAmt: total_fee.to_yuan, # 交易金额
          # memo: '', # 摘要
        }.compact_blank
      end

      def doc_for_pay_query(opts)
        platform_merchant = merchant.platform_merchant
        now = Time.current
        self_query_id = platform_merchant[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5)
        payload = {
          transCode: 'snb.steward.pay.status.query',
          channel_serial_no: self_query_id,
          merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
          orgChannelSerialNo: self[:self_trade_id], # 原请求流水号
        }.compact_blank
      end

      def doc_for_refund(opts)
        # 如果已经触发结算，则不允许进行退款
        # app_raise :already_confirmed if self[:self_confirm_id].present?
        # 过了0点就不允许退了，第二天9点要结算前一天的单
        app_raise :cannot_refund if self[:created_at] < Date.current.beginning_of_day
        ro = opts[:refund_order]
        platform_merchant = merchant.platform_merchant
        now = Time.current
        self_refund_id = platform_merchant[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5)
        ro.update(self_refund_id: self_refund_id)
        payload = {
          transCode: 'snb.confirm.guarantee.consumption',
          channel_serial_no: self_refund_id,
          merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
          transType: '2', # 1 确认，2 撤销
          orgReqDate: created_at.strftime('%Y%m%d'),# 原请求日期
          orgChannelSerialNo: self[:self_trade_id], # 原请求流水号
          transAmt: ro[:refund_fee].to_yuan, # 交易金额
          # memo: '', # 摘要
        }.compact_blank
      end

      def doc_for_refund_query(opts)
        ro = opts[:refund_order]
        platform_merchant = merchant.platform_merchant
        now = Time.current
        self_query_id = platform_merchant[:snb_config][:merchant_no] + now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(5)
        payload = {
          transCode: 'snb.steward.pay.status.query',
          channel_serial_no: self_query_id,
          merchantId: platform_merchant[:snb_config][:merchant_no], # 商户编号
          platformcd: platform_merchant[:snb_config][:platform_no], # 平台编号
          orgChannelSerialNo: ro[:self_refund_id], # 原请求流水号
        }.compact_blank
      end

    end
  end
end


