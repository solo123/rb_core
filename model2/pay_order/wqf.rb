# frozen_string_literal: true

module Ns
  class PayOrder
    class Wqf < self

      # 腾讯微企付

      # 此通道支持的pay_type
      PAY_TYPE = %w[
        wqf.h5
        wqf.app
      ]
      validates_inclusion_of :pay_type, in: PAY_TYPE

      URL = {
        pay:          '/mse-pay/payments/h5-pay',
        pay_link:     '/mse-pay/redirects',
        pay_query:    '/mse-pay/payments/',
        pay_close:    '/mse-pay/payments/',
      }

      def url_for m
        if m == :pay
          if pay_type == 'wqf.h5'
            url = WqfUtils::Url + URL[m]
          else pay_type == 'wqf.app'
            url = WqfUtils::Url + (self[:is_open] ? '/mse-pay/payments/app-pay' : '/mse-pay/payments/app-registering-pay')
          end
        else
          url = WqfUtils::Url + URL[m]
        end
        url = url + self[:out_trade_id].to_s if m == :pay_query
        url = url + self[:out_trade_id].to_s + '/close' if m == :pay_close
        url
      end

      def _forward_for(m, opts)
        url = url_for(m)
        doc = __send__("doc_for_#{m}", opts).compact_blank
        TradeLog.log id, "pooul --> upstream #{m}:", doc
        # if m == :pay_query
        #   head = pay_route.sign!(doc, url, 'GET')
        #   AsyncHttp.get(url, head: head).notify(self)
        # else
        #   head = pay_route.sign!(doc, url, 'POST')
        #   AsyncHttp.json_post(url, body: doc, head: head).notify(self)
        # end
        # comm_callback(m, opts)
        if m == :pay_query
          head = pay_route.sign!(doc, url, 'GET')
          response = HTTParty.get(url, headers: head)
        else
          head = pay_route.sign!(doc, url, 'POST')
          response = HTTParty.post(url, body: doc.to_json, headers: head)
        end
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

      def doc_for_pay(opts)
        pr_info = pay_route.basic_info
        key = SecureRandom.hex(8)
        iv = SecureRandom.hex(8)
        enc_doc = {
          ent_name: pr_info[:ent_name],
          key: key,
          iv: iv,
          bank_account_number: [self[:account_num]].to_json,
        }.compact_blank
        enc_resp = HTTParty.post(WqfUtils::Enc_Url + '/wqf/encrypt', body: enc_doc.to_json, headers: { 'content-type' => 'application/json' })
        enc = Json(enc_resp.body)[:data]
        tbel_encrypt = WqfUtils.encrypt_header(key, iv)
        self[:time_expire] = 5.minutes.after if self[:time_expire].blank?
        doc = {
          tbel_encrypt: tbel_encrypt,
          purchaser_type: 'INDIVIDUAL', # INDIVIDUAL：个人用户
          out_payment_id: id.to_s, # 申请单编号
          amount: total_fee, # 单位：分
          expire_time: self[:time_expire].strftime('%FT%T%:z'),
          currency: 'CNY',
          memo: self[:attach], # 附言
          # attachment: '', # 附加数据，在查询API中原样返回，可作为自定义参数使用。
          payee: {
            ent_id: pr_info[:channel_mch_id],
            ent_name: enc[:ent_name],
            ent_acct_id: pr_info[:ent_acct_id],
            bank_account_number_last4: pr_info[:bank_account_number_last4],
          },
          goods: [{
            good_name: body,
            good_number: '1',
            good_amount: total_fee.to_s,
          }],
          notify_url: {
            server_notify_url: Url_V2_Notifies.url_for(self),
            front_callback_url: { h5_url: self[:front_callback_url] },
          },
        }.compact_blank
        if pay_type == 'wqf.h5' && self[:account_num].present?
          doc[:payer] = {
            bank_account_numbers: enc[:bank_account_number],
          }
        end
        if pay_type == 'wqf.app'
          doc[:payer] = {
            out_payer_id: self[:payer_id],
          }
          doc[:notify_url][:front_callback_url] = {
            ios_url: self[:front_callback_url],
            android_url: self[:front_callback_url],
          }
        end
        doc
      end

      def doc_for_pay_link(opts)
        {
          id: self[:out_trade_id],
          type: 'BANK_APP',
        }.compact_blank
      end

      def doc_for_pay_query(opts)
        {}.compact_blank
      end

      def doc_for_pay_close(opts)
        {
          payment_id: self[:out_trade_id],
          close_reason: '关单',
        }.compact_blank
      end

    end
  end
end


