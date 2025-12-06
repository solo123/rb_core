# frozen_string_literal: true

module Ns
  module JsjfReq

    # METHOD = {
    #   'guide'                 => 'guide',
    #   'queryApplyResult'      => 'queryApplyResult',
    #   'queryCreidtLine'       => 'queryCreidtLine',
    #   'queryPlanList'         => 'queryPlanList',
    #   'loanConfirm'           => 'loanConfirm',
    #   'loanApplyResult'       => 'loanApplyResult',
    #   'queryRepayPlanList'    => 'queryRepayPlanList',
    #   'orderFinanceConData'   => 'orderFinanceConData',
    #   'withholdAuthConData'   => 'withholdAuthConData',
    #   'loanInfoQuery'         => 'loanInfoQuery',
    # }

    # SUFFIX = {
    #   'guide'                 => 'cmbc',
    #   'queryApplyResult'      => 'cmbc',
    #   'queryCreidtLine'       => 'cmbc',
    #   'queryPlanList'         => 'cmbc',
    #   'loanConfirm'           => 'cmbc',
    #   'loanApplyResult'       => 'cmbc',
    #   'queryRepayPlanList'    => 'common',
    #   'orderFinanceConData'   => 'cmbc',
    #   'withholdAuthConData'   => 'cmbc',
    #   'loanInfoQuery'         => 'cmbc',
    # }

    # module_function

    # 通用请求
    def comm_req action, data
      url = comm_url(action)
      AsyncHttp.form_post(url, body: data).notify(self)
      # 请求失败回调
      on_fail do |debug_doc|
        receivers.notify({ msg: :http_comm_error, debug: debug_doc })
      end
      # 请求成功回调
      on_succeed do |http|
        resp = Json(http.response)
        if resp[:errorCode] == '0000' || resp[:errorCode] == 'E208'
          receivers.notify({ code: 0, data: resp[:data] })
        else
          Debug.log(title: 'jsjf_req_error', url: url, request: data, response: resp)
          receivers.notify({ code: 900, msg: resp[:errorMessage] }) # 错误码统一给900
        end
      end
    end

    # 通用url
    def comm_url action
      now = Time.now
      doc = {
        serialNo: now.strftime('%Y%m%d%H%M%S') + SecureRandom.hex(3),
        timestamp: now.strftime('%Y%m%d%H%M%S%L'),
        guid: merchant.platform_merchant.dig(:loan, :guid), # 'BQCMBC001',
        method: action,
      }
      doc[:signature] = sign(doc)
      url = MyEnv[:jsjf_url] + "/cmbc/#{ action }" + '?' + doc.to_param
    end

    # 签名
    def sign doc
      str = [doc[:guid], doc[:timestamp], doc[:serialNo], doc[:method], MyEnv[:jsjf_key]].join('&')
      OpenSSL::Digest::MD5.hexdigest(str.to_s).upcase
    end

  end
end
