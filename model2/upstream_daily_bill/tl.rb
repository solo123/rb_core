# frozen_string_literal: true

module Ns
  class UpstreamDailyBill
    class Tl < self

      CONF = {
        orgid: '560331048160Y3V',
        appid: '00170663',
        key:   '8vyg4n7wkez1thp09uy8ngr77bl98u3j',
        url:   'https://vsp.allinpay.com/apiweb/trxfile/get',
        zipfn: '/js/websites/data/tl_bills/%s.zip',
        csvfn: '/js/websites/data/tl_bills/%s',
      }

      SD_PRIVATE_KEY = <<-EOF
-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC7oe3G2nCHfg2u
GGKguyJjQVp2HBjO/wTJwMrfj4Ou/gZmthEO8vuhp0qIAKLG/yM7xn2iwcLf1SCd
mEY6tZRKftW4tSaDM8ull4XID5E5v4n7jZ0QTBV9bKkNnY5sC/D+vEFtzeHDNnUh
NFC43yDKiKO+RPKw3m3WHvQgBUl2Cxovt7qLoF8N+BCrROIbkkOrngDG6p/SXkla
SC5qPXToPAT55syDaJINRux/btAa+pxTzcxlelgxubFy1Op5phOPMq1/VrzfXO77
Z/AYi9S9dwkhhdnekjCOETNfZCEgjBoMHXUI/vFJl72yL6bXRwD1asXeGaPjvZNu
ZMwkMtElAgMBAAECggEAAQNwb7JOxdAA++lubNkbPVK3itFv46DN/b6YhhyM1CBm
BgYj3a9aJkAP/rs/q+wCPiliy55rG65Xg69Y8G09Q/jiNt8QwHLOn1/kZoreytEg
9NRGoB0HL0IHJ9IHJ6PQlgJO6ildusa+Eh6sw+TD3jf9JOX4AkV0tth5VeReXuXd
XUlYpVv0FmhFhpNkCMY5SffS10HpeGhGFov1hy0V60CPQ82+qCM37v2EUKDCThf0
dEt/cZa6ARE1jRK9eF8x6YBbIGv+BqbjEqs8u4IydTft9K234Za8z3lv0PpKm6IP
pzkRzIF3UK60deozLRDdiG5c+2YmKX6Ha0gBCAHNoQKBgQDs9M+bbm68TcdvQOzD
qvDremOAOKi+VkgypQQuZJQLrf9YuD0/CmKQaW2sLm5Wi2xlfashLo8JOYn/IqyW
dRXh/Zoz/4JZIsicV1nfr/hLrbxBO7nbz6rDDhEzCgu8ZoERWTaW80CR+HDTTDz3
Jm+pVTCbxUKmUDxUUig6nxfQcQKBgQDKtlIEiKO8NyyZFp2E9xCAVGC/LOxGDkqY
BHUtFzZRKzhSPxtd3DpsHHi5AWC15pD4GRE1QERD6Ke3RlJCpgwfXRbgFKgR/tVe
sDqCeye/1A9W7e+t52cumXX3qj6suUigjrNdrXGifE5vEqDG6rhLELFnAGn/4hxa
KU9eqcgl9QKBgAciM6HVSEYo/UkPJlGZstkT/SzeB857IH9N0ntnEcHsQhS0rztX
n7IDSob1euLmHaRMjTtZgHrhnZLtw05gRgFgtiS8m3r9fhae1pjSXmJA37sDBkxk
yxpGMSRdOA868sXH7snKlvYOCa+Cyw8RvCjX5Le7z47cOYS8WHOzWG8xAoGBAJAI
d8Js7BpCAdhMr2PYwMrOKWftHXyxjuLw1+lQAvItiXk3CdTpNEG5ATZC+lqFFyCR
fx6dKWQvHWwl9TESFq76T9SsGLegoC8FfK1VoGq23KdhrNmeADymIaH2P04u4KHk
gyHeqU1QkdJuI/rysDv2AnczXh3IpWiSzahvbp05AoGBAMT+tKtTQRbF8McyfXe3
f1epguQ9cBsOruxTUp+dVji+/ZYOUU0uaBhN0rXSDzSnmfv018p+hfENRl0kYw6S
T4IcJLkkOpJBu61W8OHWQbgafYwRzDgT2YAOFlPp7GRwAxt99LxvVGbsuPLajLb5
wTxFQx14tM90QYkl3YkWfmYu
-----END PRIVATE KEY-----
EOF

      SD_PUBLIC_KEY = <<-EOF
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAu6Htxtpwh34NrhhioLsi
Y0FadhwYzv8EycDK34+Drv4GZrYRDvL7oadKiACixv8jO8Z9osHC39UgnZhGOrWU
Sn7VuLUmgzPLpZeFyA+ROb+J+42dEEwVfWypDZ2ObAvw/rxBbc3hwzZ1ITRQuN8g
yoijvkTysN5t1h70IAVJdgsaL7e6i6BfDfgQq0TiG5JDq54Axuqf0l5JWkguaj10
6DwE+ebMg2iSDUbsf27QGvqcU83MZXpYMbmxctTqeaYTjzKtf1a831zu+2fwGIvU
vXcJIYXZ3pIwjhEzX2QhIIwaDB11CP7xSZe9si+m10cA9WrF3hmj472TbmTMJDLR
JQIDAQAB
-----END PUBLIC KEY-----
EOF

      CONFSD = {
        orgid: '553458000007TPE',
        appid: '00225812',
        # key:   '15165367561',
        url:   'https://vsp.allinpay.com/cusapi/trxfile/get',
        zipfn: '/js/websites/data/tl_bills/%s.zip',
        csvfn: '/js/websites/data/tl_bills/%s',
      }

      def self.download(w_date = Date.yesterday)
        doc = {
          orgid: CONF[:orgid],
          cusid: CONF[:orgid],
          appid: CONF[:appid],
          date: w_date.strftime('%Y%m%d'),
          randomstr: SecureRandom.hex(4),
        }
        doc.merge!(sign: digest_md5(doc.merge(key: CONF[:key]).to_signing_str).upcase)
        response = HTTParty.post(CONF[:url], body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        resp = Json(response.body)
        if resp[:retcode] == 'SUCCESS' && resp[:sign]&.downcase == digest_md5(resp.merge(key: CONF[:key]).to_signing_str)
          zipfn = CONF[:zipfn] % (CONF[:orgid] + '-' + w_date.strftime('%Y%m%d'))
          File.write(zipfn, HTTParty.get(resp[:url]).body) unless File.exists?(zipfn)
          csvfn = CONF[:csvfn] % (CONF[:orgid] + '-' + w_date.strftime('%Y%m%d'))
          Archive::Zip.extract(zipfn, csvfn)
          arr = File.read(csvfn + "/#{ CONF[:orgid] }.csv").encode('UTF-8', 'GBK').split("\r\n")[1..-1]
          make_details(arr, w_date)
        else
          Debug.log title: 'tl_bill_download_err', resp: resp
        end
        # 山东通联
        doc = {
          orgid: CONFSD[:orgid],
          cusid: CONFSD[:orgid],
          appid: CONFSD[:appid],
          date: w_date.strftime('%Y%m%d'),
          randomstr: SecureRandom.hex(4),
          signtype: 'RSA',
        }
        str = doc.stringify_keys.to_a.sort.map { |arr| arr.join('=') }.join('&')
        pkey = OpenSSL::PKey::RSA.new(SD_PRIVATE_KEY)
        doc[:sign] = Base64.strict_encode64(pkey.sign(OpenSSL::Digest::SHA1.new, str))
        response = HTTParty.post(CONFSD[:url], body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
        resp = Json(response.body)
        # 这里只有一次，验签先免了。以后写了通用的rsa验签，再加上这里
        if resp[:retcode] == 'SUCCESS'
          zipfn = CONFSD[:zipfn] % (CONFSD[:orgid] + '-' + w_date.strftime('%Y%m%d'))
          File.write(zipfn, HTTParty.get(resp[:url]).body) unless File.exists?(zipfn)
          csvfn = CONFSD[:csvfn] % (CONFSD[:orgid] + '-' + w_date.strftime('%Y%m%d'))
          Archive::Zip.extract(zipfn, csvfn)
          arr = File.read(csvfn + "/#{ CONFSD[:orgid] }.csv").encode('UTF-8', 'GBK').split("\r\n")[1..-1]
          make_details(arr, w_date)
        else
          Debug.log title: 'sdtl_bill_download_err', resp: resp
        end
      end

      DETAIL_DICT = {
        cusid:               '商户号',
        _1:                  '门店名称',
        terminal_id:         '终端号',
        trade_time:          '交易时间',
        trade_type:          '交易类型',
        _2:                  '交易批次号',
        _3:                  '凭证号',
        out_trade_id:        '上游订单号',
        user_info:           '用户信息',
        card_type:           '卡类别',
        _4:                  '发卡行机构代码',
        _5:                  '发卡行名称',
        total_fee:           '交易金额',
        trade_fee:           '手续费',
        trade_date:          '交易日期',
        ch_trade_id:         '通联单号',
        pay_order_id:        '普尔订单号',
        attach:              '商户备注',
        appid:               '应用id',
        _6:                  '原始金额',
        settle_fee:          '结算金额',
        _7:                  '产品类型',
        _8:                  '分期贴息',
        _9:                  '原交易单号',
        _10:                 'xxx',
        _11:                 'xxx',
        _12:                 'xxx',
      }
      DETAIL_KEYS = DETAIL_DICT.keys
      def self.make_details(arr, w_date)
        arr.each do |line|
          h = {}

          line.split(',').each_with_index do |fv, n|
            k = DETAIL_KEYS[n]
            next if k.to_s.start_with?('_')
            v = fv.presence&.strip
            if k =~ /_fee$/i && v
              v = v.to_s.to_cent
            end
            h[k] = v
          end
          next unless h[:pay_order_id]
          # 通联的账单只有成功的，通道不带退款功能
          # h[:trade_state] = 0 # 支付成功
          # h[:trade_at] = h[:trade_date] + ' ' + h[:trade_time]
          # 20201109 更改，如果是带退货字样的，就是退款
          if h[:trade_type]['退货']
            h[:trade_state] = 1 # 转入退款
            ro = RefundOrder.where(_id: h[:pay_order_id]).first
            h[:refund_order_id] = ro&._id
            h[:pay_order_id] = ro&.pay_order_id
            h[:trade_at] = h[:trade_date] + ' ' + h[:trade_time]
          else
            h[:trade_state] = 0 # 支付成功
            h[:trade_at] = h[:trade_date] + ' ' + h[:trade_time]
          end

          if h[:refund_order_id]
            fee = h.delete(:total_fee)
            h[:refund_fee] = -1 * fee
          end

          doc = h + { w_date: w_date }
          self.Constget(h[:refund_order_id] ? 'refund' : 'success').create! doc
        end
      end

      def self.wirte_pooul_bill(w_date)
        #只会存在一条记录
        of_date(w_date).includes(:pay_order).each do |ub|
          next unless ub.pay_order?
          # next if ub[:pay_order_id].to_s.in?(['5facd96a66a53a38e33e683b', '5facda0166a53a41a73e7a85', '5facdac266a53a41a73e7ae6', '5facdb4366a53a321b3e614c', '5facdc2466a53a38e33e68db', '5facdcdc66a53a41a73e7ba3', '5face23c66a53a41a73e7dca', '5facc1bd66a53a321b3e5da8', '5facc5e466a53a38e33e61d8', '5facd34466a53a41a73e772c'])
          # next if ub[:ch_trade_id].to_s.in?(['112044790000931562','112044790000931564','112044790000931523','112044790000931524','112044790000931526','112044790000931527','112044790000931531','112044790000931533','112044790000931544','112044790000931545','112044790000931547','112044790000931548','122062880000163201','122062880000163031','122062880000163039','122062880000163040','122062880000163043','122062880000163223','122062880000163230','122062880000163234','122062880000163080','122062880000163081','122062880000163103','122062880000163107','122062880000163110','122021110000171987','122021110000171991','122053380000447158','122053380000447183','122053380000447187','122053380000447880','122053380000447218','122053380000447246','122062880000163185','122062880000163193','122062880000163021','122062880000163062'])

          bill_info = ub.except(%i[_id _type cusid terminal_id trade_time trade_type trade_date appid])
          po = ub.pay_order
          # 20200824 add 更新pay_order和trade_order的bank_type字段
          po.update(bank_type: ub.card_type)

          m = po.merchant

          # 如果银行卡交易在对账单中有，而普尔系统状态非成功，需冲正
          if po.bank_card? && po.trade_state != 0
            m = po.merchant
            pay_type = ub.card_type == '信用卡' ? 'bank_card.credit' : 'bank_card.deposit'
            q = { merchant_id: m.id, pay_type: pay_type }
            pr = PayRoute.enabled.where(q).sample
            if pr.nil? && m === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
              q[:merchant_id] = m[:platform_merchant_id]
              pr = PayRoute.enabled.where(q).sample
            end
            next if pr.nil?
            next if pr[:settle_rate].blank?
            settle_rate = pr[:settle_rate]
            trade_fee = calc_trade_fee(po.total_fee, settle_rate)
            if pay_type == 'bank_card.deposit' # 如果储蓄卡刷卡，有封顶手续费
              trade_fee = pr[:top_fee].to_i if trade_fee > pr[:top_fee].to_i
            end
            settle_fee = po.total_fee - trade_fee
            doc = {
              trade_state: 0,
              pay_type: pay_type,
              pay_route_id: pr.id,
              ch_trade_id: ub.ch_trade_id,
              out_trade_id: ub.out_trade_id,
              settle_rate: settle_rate,
              trade_fee: trade_fee,
              settle_fee: settle_fee,
              user_info: ub.user_info,
              updated_at: Time.strptime((ub.trade_date + ' ' + ub.trade_time), '%Y-%m-%d %H:%M:%S').to_i,
            }.compact
            po.update!(doc) rescue Debug.log(title: 'tl_bank_card_bill_err', doc: doc)
          end
          # 20201105 如果配置中有针对通联月结的，却要展示为外收，这种特殊需求从系统配置读。此时只能以我们系统记录的trade_fee settle_fee为准
          if po[:platform_merchant_id].present? && SysConfig.first[:gateway_out_sepcial_merchant_id] == po[:platform_merchant_id]
            bill_info.except!(%i[trade_fee settle_fee])
          end
          # 20201105 通联网关支付，并且是b2c时，如果上游返回的card_type字段与系统的pay_type不准，那么更新trade_fee，便于发现问题所在
          if po.pay_type['gateway.b2c']
            [{ card_type: '信用卡', pay_type: 'gateway.b2ccredit' }, { card_type: '存折', pay_type: 'gateway.b2cdeposit' }].each do |h|
              if bill_info[:card_type] == h[:card_type] && po[:pay_type] != h[:pay_type]
                pr = PayRoute::Tl.enabled.where({ merchant_id: po[:merchant_id], pay_type: h[:pay_type] }).sample
                if pr.nil? && po[:platform_merchant_id].present?
                  pr = PayRoute::Tl.enabled.where({ merchant_id: po[:platform_merchant_id], pay_type: h[:pay_type] }).sample
                end
                if pr.nil?
                  po.update(tl_gateway_error: true)
                else
                  trade_fee = calc_trade_fee((pr[:is_out_fee] ? po[:settle_fee] : po[:total_fee]), pr[:settle_rate])
                  po.update(trade_fee: trade_fee)
                  TradeOrder.where(biz_id: po.id).first&.update(trade_fee: trade_fee)
                end
              end
            end
          end
          order_info = po.slice(PO_FLIST) + { partner_mch_id: m.try(:partner_mch_id), short_name: m.business[:short_name] }
          sleep(0.1) # 这里是主从的原因，加上确保一定能查询到
          pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: ub[:cusid], merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
          pbs.pooul_daily_bill_details.create!(bill_info + order_info, PooulDailyBillDetail::Tl)
        end
      end

    end
  end
end
