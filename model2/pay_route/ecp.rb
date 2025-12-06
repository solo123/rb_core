# frozen_string_literal: true

module Ns
  class PayRoute
    class Ecp < self

      # 民生分销易转账支付

      def basic_info
        {
          # _id: _id,
          # sp_mch_id: sp_mch_id,
          # channel_mch_id: channel_mch_id,
          # channel_key_pwd: channel_key_pwd
        }
      end

      def sign!(doc)
        if merchant === TenantMerchant
          pm = merchant.platform_merchant
        else
          pm = merchant
        end
        transCode = doc.delete(:transCode)
        now = Time.current
        {
          transCode: transCode, # 交易码
          transType: '000010', # 交易业务类型，固定000010
          version: '02',
          reqSeq: SecureRandom.hex(16), # 请求方流水号
          reqTime: now.strftime('%Y%m%d%H%M%S%L'),
          transDate: now.strftime('%Y%m%d'),
          transTime: now.strftime('%H%M%S%L'),
          charset: 'UTF-8',
          merchantNum: pm.cmbc_config[:ecp_merchant_num],
          productCode: '10030011', # 需要去要下产品编码
          systemCode: '734', # 系统编号
          remark: '',
          reserve: '',
          reserve2: '',
          sgntr: CmbcUtils.sign(doc, pm),
          body: CmbcUtils.encrypt(doc)
        }
      end

      def decrypt context
        if merchant === TenantMerchant
          pm = merchant.platform_merchant
        else
          pm = merchant
        end
        CmbcUtils.decrypt(context, pm)
      end

      def verify sgntr, body
        if merchant === TenantMerchant
          pm = merchant.platform_merchant
        else
          pm = merchant
        end
        CmbcUtils.verify(sgntr, body)
      end

    end
  end
end
