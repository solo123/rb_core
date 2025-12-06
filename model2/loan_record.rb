#frozen_string_literal: true

module Ns
  class LoanRecord
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :status, type: Integer, default: -1 # 申请状态，-1: 初始化, 1: 处理中, 2: 通过, 3: 失败
    field :loan_fee, type: Integer # 借款金额

    belongs_to :loan_apply, index: true
    belongs_to :merchant, index: true

    class Jsjf < self

      include JsjfReq

      # 借款申请
      def loan_confirm
        m = self.merchant
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          applyId: loan_apply.out_apply_id, # 授信编号
          faceId: face_id, # 人脸识别结果
          periodId: period_id, # 还款试算选择的唯一值
          loanAmt: loan_fee.to_yuan, # 借款金额
          accountType: '12', # 11: 对私, 12: 对公
          accountName: m.dig(:cmbc_info, :fundAccName), # 户名
          accountNumber: m.dig(:cmbc_info, :fundAcc), # 账号
          # phoneNumber: phone_number, # 收款对应手机号，对私必填
          bankId: '0305', # 收款账户-银行编码，对公必填
          bankName: '民生银行', # 收款银行，对公必填
          branchName: m.dig(:cmbc_info, :ecp_bank_branch), # 收款账户-银行分支行名称
          branchProvince: m.platform_merchant.dig(:cmbc_config, :ecp_bank_branch_province), # 收款账户-银行分支行省份
          branchCity: m.platform_merchant.dig(:cmbc_config, :ecp_bank_branch_city), # 收款账户-银行分支行城市
        }
        comm_req('loanConfirm', data)
      end

      # 借款进度查询
      def loan_query records
        # data = {
        #   applyStatusQuery: [{ putoutId: putout_id }],
        # }
        putout_ids = records.map{ |r| { putoutId: r.try(:putout_id) } if r.try(:putout_id) }.compact
        data = 'applyStatusQuery=' + putout_ids.to_json
        comm_req('loanApplyResult', data)
      end

      # 还款计划查询
      def repay_plan_list
        data = {
          productId: 'JXSD00007',
          putoutId: putout_id,
        }
        comm_req('queryRepayPlanList', data)
      end

    end

  end
end
