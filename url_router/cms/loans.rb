#frozen_string_literal: true

module Ns
  class Url_Cms_Loans < AppBase

    before do
      login_required!
      halt_err :not_tenant unless curr_merchant.tenant_merchant?
    end

    # 查询apply
    get '/apply' do
      apply = LoanApply::Jsjf.where(merchant_id: curr_mid).in(status: [1, 2]).desc(:updated_at).first
      halt_ok data: apply
    end

    # 用款记录
    get '/records' do
      apply = LoanApply::Jsjf.where(merchant_id: curr_mid, status: 2).desc(:updated_at).first
      halt_err :apply_empty if apply.blank?
      halt_ok data: page_by_created_at(apply.loan_records.ne(status: -1))
    end

    # 获取授信页面入口url
    apost '/guide' do
      # 需要做限制，如果是已有处理中或者通过状态的，就不能再申请
      if LoanApply::Jsjf.where(merchant_id: curr_mid).in(status: [1, 2]).first
        halt_err :already_apply
      else
        apply = LoanApply::Jsjf.create!(merchant_id: curr_mid)
        apply.guide(@t[:city_code]).notify(self)
        on_finish do |opts|
          # 成功要对apply做处理
          if opts[:code] == 0
            apply.update!(customer_id: opts[:data][:customerId])
            opts[:data].slice!(:url)
          end
          halt_ok opts
        end
      end
    end

    # 从江山授信页面返回后，更新apply
    put '/apply' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: -1, _id: @t[:tradeno])
      apply.update!(status: 1, out_apply_id: @t[:out_apply_id])
      halt_ok
    end

    # 授信额度查询
    apost '/quota_query' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      apply.quota_query.notify(self)
      on_finish do |opts|
        # 成功要对apply做处理
        if opts[:code] == 0
          apply.update!(
            avail_fee: opts[:data][:availAmt].to_cent,
            used_fee: opts[:data][:usedAmt].to_cent,
            start_date: opts[:data][:startDate].to_date,
            end_date: opts[:data][:endDate].to_date,
            quota_status: opts[:data][:status],
            min_loan_fee: opts[:data][:minLoanAmt].to_cent,
            max_loan_fee: opts[:data][:maxLoanAmt].to_cent,
          )
          opts[:data] = apply.slice(:contract_fee, :avail_fee, :used_fee, :start_date, :end_date, :quota_status, :min_loan_fee, :max_loan_fee)
          opts[:data][:records_count] = apply.loan_records.ne(status: -1).count
          opts[:data][:records_succ_count] = apply.loan_records.where(status: 2).count
        end
        halt_ok opts
      end
    end

    # 还款试算
    apost '/plan_list' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      apply.plan_list(@t[:loan_fee]).notify(self)
      on_finish do |opts|
        halt_ok opts
      end
    end

    # 人脸识别入口
    apost '/face' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      apply.face(@t[:url]).notify(self)
      on_finish do |opts|
        halt_ok opts
      end
    end

    # 获取贷款协议
    apost '/loan_agreement' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      apply.loan_agreement(@t[:loan_fee], @t[:term]).notify(self)
      on_finish do |opts|
        halt_ok opts
      end
    end

    # 获取代扣协议
    apost '/withhold_agreement' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      apply.withhold_agreement.notify(self)
      on_finish do |opts|
        halt_ok opts
      end
    end

    # 借款申请
    apost '/loan_confirm' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      record = LoanRecord::Jsjf.create!(loan_apply_id: apply.id, merchant_id: apply.merchant_id, face_id: @t[:face_id], period_id: @t[:period_id], loan_fee: @t[:loan_fee])
      record.loan_confirm.notify(self)
      on_finish do |opts|
        # 成功要对record做处理
        if opts[:code] == 0
          record.update(putout_id: opts[:data][:putoutId], status: 1)
          opts[:data] = {}
        end
        halt_ok opts
      end
    end

    # 借款进度查询
    apost '/loan_query' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      records = apply.loan_records.in(_id: @t[:_ids]).all
      records.first.loan_query(records).notify(self) # 不合理
      on_finish do |opts|
        # 成功要对record做处理
        if opts[:code] == 0
          data = []
          opts[:data][:applyStatusQueryResult].each do |apply_result|
            record = LoanRecord::Jsjf.find_by(putout_id: apply_result[:putoutId])
            result = apply_result[:result]
            record.update(audit_time: apply_result[:auditTime], status: (result == '0' ? 2 : (result == '1' ? 1 : 3)))
            data << record.slice(:_id, :status)
          end
          opts[:data] = data
        end
        halt_ok opts
      end
    end

    # 还款计划查询
    apost '/repay_plan_list' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      record = apply.loan_records.find(@t[:_id])
      record.repay_plan_list.notify(self)
      on_finish do |opts|
        # 成功要对record做处理
        # if opts[:code] == 0
        # end
        halt_ok opts
      end
    end

    # 借款信息查询
    apost '/loan_info' do
      apply = LoanApply::Jsjf.find_by(merchant_id: curr_mid, status: 2)
      apply.loan_info(@t[:repay_date]).notify(self)
      on_finish do |opts|
        halt_ok opts
      end
    end

  end
end
