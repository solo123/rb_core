#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class PayOrder
    class Unipay < self

      #HTTP_HOST = 'https://tt.lfqpay.com'
      #HTTP_HOST ="https://tt.lfqpay.com:343"
      HTTP_HOST ="https://interface.lfqpay.com"
      # TargetUrl = HTTP_HOST + '/lfq-pay/gateway/api/backTransRequest.do'
      #TargetUrl = "http://127.0.0.1:3000/notify"
      TargetUrl = {
          pay: HTTP_HOST + '/lfq-pay/gateway/api/backTransRequest.do',
          query: HTTP_HOST + '/lfq-pay/gateway/api/singleQueryRequest.do',
          confirm: HTTP_HOST + '/lfq-pay/gateway/api/backConfirmRequest.do',
          refund: HTTP_HOST + '/lfq-pay/gateway/api/backCancelRequest.do',
          sms: HTTP_HOST + '/lfq-pay/gateway/api/backSMSCodeRequest.do'
      }

      ERR_MSG = {
          '0361' => "卡号无效,请确认后重新输入",
          '0365' => "密码,有效期或CVN2有误,请重新输入",
          '0148' => "交易短信验证码验证失败",
          '0117' => "该卡暂不支持分期业务",
          '0143' => "交易受限",
          '0113' => "身份证格式错误",
          '0170' => "身份信息认证错误（姓名、身份证、手机号输入错误)",
          '0110' => "上游渠道错误",
          '0140' => "单笔金额不能小于600",
          '0134' => "未生成此交易数据",
          '0132' => "不能重复撤销订单"
      }


      def des_enc(txnTime, passwd)
        alg = "DES-EDE3-CBC"
        des_key = "nZ4wJs6L"
        des = OpenSSL::Cipher::Cipher.new(alg)
        des.pkcs5_keyivgen(passwd, des_key)
        des.encrypt
        cipher = des.update(txnTime)
        cipher << des.final
        return Base64.encode64(cipher)
      end

      def init_common_info(route, order)
        # {
        #     version: "1.0.0",
        #     encoding: "utf-8",
        #     merId: "GZW-001", #商户编号
        #     merName: "交易测试", # 商户名称
        #     merAbbr: "交易测试", #商户简称
        #     #merPwd: merPwd_p,
        #     #txnTime:  "20171212015030"
        #     txnTime: txnTime_p
        # }
        txnTime_p = Time.now.strftime("%Y%m%d%H%M%S")
        #enc_passwd = "12345678"
        #enc_passwd = "2RebWFbA"
        enc_passwd=route.channel_key
        cert_id_p = get_cert_id
        #enc_passwd = des_enc(txnTime_p, "12345678")
        {
            version: "1.0.0",
            encoding: "utf-8",
            merId: route.channel_mch_id, #商户编号
            merName: order[:merchant_name], # 商户名称
            merAbbr: order[:merchant_abbr], #商户简称
            #merId:"SH-PEHD-127000-3567-0000",
            #merName: "深圳市平克茶业文化发展有限公司",
            #merAbbr: "平客茶业",
            txnTime: txnTime_p,
            merPwd: enc_passwd,
            certId: cert_id_p.to_s
        }
      end

      def doc_for_pay

        common_info = init_common_info(self.pay_route, self)
        #puts "common_info is #{common_info}"
        # customer_info_p = {
        #     cvn: "167",
        #     name: "王丹",
        #     validDate: "0822",
        #     phone: "13888888888",
        #     idCard: "330901198808018886",
        #     encoding: "utf-8",
        #     type: "01"
        # }
        customer_info_p = {
            cvn: self[:cvn],
            name: self[:customer_name],
            validDate: self[:valid_date],
            phone: self[:phone],
            idCard: self[:id_card],
            encoding: "utf-8",
            type: "01" # 证件类型:身份证
        }

        extra_info = {
            txnType: "01", # 业务类型:交易
            txnTerms: self[:terms], # 分期数
            txnAmt: self[:total_fee], #   总金额，单位分
            accNo: self[:card_num], #卡号
            orderId: id,
            backUrl: self[:callback_url], # 回调地址
            customerInfo: generateCustomerInfo(customer_info_p),
            firstPay: self[:first_pay],
            smsCode: self[:sms_code]
        }
        u = common_info.merge(extra_info)
        puts "u pay is #{u}"

        return u

      end


      def get_cert_id
        key_dir = APP_CONF[:key_dir]
        raw = File.read "#{key_dir}/fundshare.cer"
        certificate = OpenSSL::X509::Certificate.new raw
        serial = certificate.serial
      end

      def generateCustomerInfo(info)
        str = "{" + info[:type] + "|" + info[:idCard] + "|" + info[:name] + "|" + info[:phone]
        str = str + "|" + "||" + info[:cvn] + "|"+ info[:validDate] + "}"
        #puts "str is #{str}"
        encoded = str.force_encoding(info[:encoding])
        #puts "encoded is #{encoded}"
        base64 = Base64.encode64(encoded)
        #puts "base64 is #{base64.chop}"
        return base64.delete("\n")
      end


      def doc_for_query

        common_info = init_common_info(self.pay_route, self)
        extra_info = {
            txnType: "73", #查询
            orderId: id
        }
        return common_info.merge(extra_info)
      end


      def doc_for_refund(refund_order)
        common_info = init_common_info(self.pay_route, self)
        extra_info = {
            txnType: "04", #退款
            contractsCode: self.ch_trade_id,
            backUrl: "http://pooulnotify.free.ngrok.cc/notify"
        }
        return common_info.merge(extra_info)
      end

      def doc_for_confirm
        common_info = init_common_info(self.pay_route, self)
        #puts "common_info is #{common_info}"


        extra_info = {
            txnType: "91", # 业务类型:确认收货
            contractsCode: self.ch_trade_id,
            backUrl: "http://pooulnotify.free.ngrok.cc/notify"
        }

        return common_info.merge(extra_info)
      end

      def doc_for_sms
        common_info = init_common_info(self.pay_route, self)
        #puts "common_info is #{common_info}"


        extra_info = {
            txnType: "13", # 业务类型:短信
            mobile: self[:mobile] #手机号码
        }

        u = common_info.merge(extra_info)
        puts "u sms is#{u}"

        return u
      end


      def doc_for_prepay
        {
            trade_id: id,
            mch_trade_id: self.mch_trade_id,
            pay_url: "http://ma.pooulcloud.cn/api/#{self.merchant.id}/#{id}"
        }
      end

      def doc_for_prepay_query
        {
            trade_id: id,
            mch_trade_id: self.mch_trade_id,
            trade_state: -10,
            terms: self[:terms],
            total_fee: self[:total_fee]
        }
      end


      def doc_from_refund_resp(resp_doc, refund_order)
        info = {
            code: resp_doc["respCode"] == '0000' ? 0 : 1,
        }
        if (info[:code] == 0)
          info[:msg] = "Success"
          info[:data] ={}
          info[:data][:trade_state] = 13
          info[:data][:trade_info] = "退款成功"
        else
          info[:msg] = ERR_MSG[resp_doc["respCode"]]
          info[:error_msg] = ERR_MSG[resp_doc["respCode"]]
        end
        return info
      end

      def doc_for_preorder
        extra_info = {
            txnType: "13", # 业务类型:短信
            mobile: "138888" #手机号码
        }

        return extra_info


      end
    end
  end
end

