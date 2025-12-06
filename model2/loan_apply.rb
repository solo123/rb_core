#frozen_string_literal: true

module Ns
  class LoanApply
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :status, type: Integer, default: -1 # 申请状态，-1: 初始化, 1: 处理中, 2: 通过, 3: 失败, 4: 到期, 5: 冻结

    has_many :loan_records

    belongs_to :merchant, index: true

    class Jsjf < self

      include JsjfReq

      # 江山金服的额度状态，暂时不自动更新
      # QuotaStatus = {
      #   '0' => 1, # 处理中，未生效
      #   '1' => 2, # 已生效，通过
      #   '2' => 5, # 已冻结，冻结
      #   '3' => 4, # 已过期，到期
      #   '5' => 3, # 已拒绝，失败
      # }

      # 获取授信页面入口url
      def guide city_code
        m = self.merchant
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          tradeno: id,
          phoneNo: m.dig(:owner, :mobile), # 授权申请人手机号
          enterpriseName: m.dig(:corporate, :full_name), # 企业名称
          socialCreditCode: m.dig(:corporate, :license_num), # 统一社会信用代码
          coreEnterpriseName: m.platform_merchant.dig(:corporate, :full_name), # 核心企业名称
          coreEnterpriseCode: m.platform_merchant_id, # 核心企业编号
          legalRepresenName: m.dig(:owner, :name), # 法人姓名
          # legalRepresenPhone: '', # 法人手机号
          # businessAddress: '', # 经营地址
          # businessArea: '', # 经营面积
          url: '/pages/finance/finance_status/finance_status', # 小程序的回调url
          userId: m.id, # 商户编号
          cityCode: city_code,
        }
        comm_req('guide', data)
      end

      # 授信进度查询
      def apply_query
        m = self.merchant
        data = {
          mobile: m.dig(:owner, :mobile), # 手机号
          applyId: out_apply_id, # 上游返回申请单号
          customerId: customer_id, # 上游的客户号
        }
        comm_req('queryApplyResult', data)
      end

      # 授信额度查询
      def quota_query
        m = self.merchant
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          mobile: m.dig(:owner, :mobile), # 手机号
          contractId: contract_id, # 上游返回的额度编号
          customerId: customer_id, # 上游的客户号
        }
        comm_req('queryCreidtLine', data)
      end

      # 还款试算
      def plan_list loan_fee
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          trialAmt: loan_fee.to_yuan, # 贷款金额
          customerId: customer_id, # 上游的客户号
        }
        comm_req('queryPlanList', data)
      end

      # 人脸识别入口
      def face url
        m = self.merchant
        data = {
          applyId: out_apply_id, # 上游返回申请单号
          url: url,
          userId: m.id,
        }
        comm_req('face', data)
      end

      # 借款信息查询
      def loan_info repay_date
        m = self.merchant
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          mobile: m.dig(:owner, :mobile), # 手机号
          customerId: customer_id, # 上游返回的额度编号
          repayDate: repay_date, # 查询日期 yyyymmdd
        }
        comm_req('loanInfoQuery', data)
      end

      # 获取贷款协议
      def loan_agreement loan_fee, term
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          loanAmt: loan_fee.to_yuan, # 贷款金额
          loanTerm: term, # 贷款期限
          customerId: customer_id, # 客户号
        }
        comm_req('orderFinanceConData', data)
      end

      # 获取代扣协议
      def withhold_agreement
        m = self.merchant
        data = {
          productId: 'JXSD00007', # 产品编号，固定
          mobile: m.dig(:owner, :mobile), # 手机号
        }
        comm_req('withholdAuthConData', data)
      end

    end

  end
end
