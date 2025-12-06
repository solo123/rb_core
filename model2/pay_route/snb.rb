# frozen_string_literal: true

module Ns
  class PayRoute
    class Snb < self

      # 苏宁

      def basic_info
        {
          # _id: _id,
        }
      end

      def sign! data
        transCode = data.delete(:transCode)
        channel_serial_no = data.delete(:channel_serial_no)
        payload = data
        platform_merchant = merchant.tenant_merchant? ? merchant.platform_merchant : merchant
        secret_key = SecureRandom.hex(20)
        now = Time.current
        doc = {
          appCode: platform_merchant[:snb_config][:app_code],
          channelSerialNo: channel_serial_no,
          timestamp: now.strftime('%F %T'),
          algorithm: 'SHA256withRSA',
          channelId: platform_merchant[:snb_config][:channel_no],
          secretKey: SnbUtils.encrypt_key(secret_key, platform_merchant),
          transCode: transCode,
          terminal: '5',
          ipAddress: '119.23.228.201',
        }
        sign_doc = payload.merge(doc)
        doc[:signature] = SnbUtils.sign(sign_doc, platform_merchant)
        doc[:payload] = SnbUtils.encrypt(payload, secret_key)
        doc
      end

      def decrypt doc
        platform_merchant = merchant.tenant_merchant? ? merchant.platform_merchant : merchant
        secret_key = SnbUtils.decrypt_key(doc[:secretKey], platform_merchant)
        SnbUtils.decrypt(doc[:payload], secret_key)
      end

      def verify doc, payload
        platform_merchant = merchant.tenant_merchant? ? merchant.platform_merchant : merchant
        SnbUtils.verify(doc.except(:payload).merge(payload), doc[:signature], platform_merchant)
      end

    end
  end
end
