#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module TranDoc
    module Unipay
      extend CommTranDoc


      TRADE_STATE = {
          'PROCESS' => [2, '未支付'],
          'INIT' => [2, '未支付'],
          'SUCCESS' => [0, '支付成功'],
          'CANCELED' => [3, '已关闭'],
          'CONFIRMED' => [11, '已确认收货']
      }

      CONTRACT_STATE ={
          '0' => [0,'支付成功'],
          '1' => [11, '已确认收货'],
          '5' =>  [13, '已退款成功']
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
          '0134' => "未生成此交易数据"
      }

      module_function

      def _translate(r, type, pay_order)
        a = {
            code: r[:respCode] == '0000' ? 0 : 1,
        }
        if a[:code] == 0
          a[:msg] = "Success"
        else
          a[:error_code] = r[:respCode]
          a[:msg] = ERR_MSG[r[:respCode]]
          a[:error_msg] = ERR_MSG[r[:respCode]]
        end

        return a unless a[:code] == 0

        if r[:txnType] == '01' && r[:respCode] == '0000'
          trade_state, trade_info = TRADE_STATE['SUCCESS']
        end

        if r[:txnType] == '91' && r[:respCode] == '0000'
          trade_state, trade_info = TRADE_STATE['CONFIRMED']
        end


        if r[:txnType] == '73' && r[:respCode] == '0000'
          trade_state, trade_info = CONTRACT_STATE[r[:contractsState]]
        end

        data = {
            ch_trade_id: r[:contractsCode],
            terms: r[:txnTerms],
            first_amount: r[:amount],
            poundage: r[:poundage],
            remain_amount: r[:remainAmount],
            sum_amount: r[:sumAmount],
            cancel_amount: r[:cancelAmount],
            total_amount: r[:txnAmt]
        }
        data.merge!(trade_state: trade_state, trade_info: trade_info)

        # if pay_order[:pay_type] == 'wechat.jsurl' && r[:token_id].present?
        #   data[:pay_url] = 'https://pay.swiftpass.cn/pay/jspay?token_id=%s&showwxtitle=1' % r[:token_id]
        # end
        a.merge(data: data)
      end

    end
  end
end

