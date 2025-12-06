module Ns
  class PayRoute
    class Ccb < self

      # 建行微信通道

      def basic_info
        {
          sub_mch_id: channel_mch_id,
          channel_key: channel_key,
          ccb_pos_id: ccb_pos_id
        }
      end

      def sign!(doc)
        if doc[:requestXml]
          doc
        else
          if doc[:TXCODE]['PAY'] # 建行反扫 pay 和 pay_query
            str = doc.except(:PROINFO, :REMARK1, :REMARK2).to_a.map { |arr| arr.join('=') }.join('&')
            key = channel_key[-30, 30]
            doc.merge! ccbParam: CcbUtils.micro_sign(str, key)
          elsif doc[:TXCODE] == '530590' # 小程序支付 JSAPI支付
            str = doc.to_a.map { |arr| arr.join('=') }.join('&')
            doc.merge! MAC: Digest::MD5.hexdigest(str)
          else
            str = doc.to_a.map { |arr| arr.join('=') }.join('&')
            str = str + '&PUB=' + channel_key[-30, 30]
            doc.merge! MAC: Digest::MD5.hexdigest(str)
          end
        end
      end

      def verify doc
        if doc[:SIGN].to_s.strip != ''
          str = doc.except(:SIGN, :ERRCODE, :ERRMSG, :QRCODETYPE).to_a.map{ |d| d.join('=') }.join('&')
          CcbUtils.ccb_verify(doc[:SIGN], str, channel_key)
        else
          nil
        end
      end

    end
  end
end
