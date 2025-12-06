# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_Balances < AppBase
    before do
      login_required!
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(params[:merchant_id])
    end

    # 查询商户当前账户余额
    get '/?' do
      privs_required! params[:merchant_id], 'Bill/r'

      halt_ok data: BalanceAccount.where(merchant_id: params[:merchant_id])
    end

    # 获取平台商户下所有指定商户的余额
    post '/tenant_balances' do
      m = Merchant.find(params[:merchant_id])
      halt_err :not_internal_merchants unless (@t[:merchant_ids] - m.descendant_ids).empty?

      data = {}
      @t[:merchant_ids].each { |mid| data[mid] = 0 }
      qable = BalanceAccount.in(merchant_id: @t[:merchant_ids])
      qable = qable.where(account_type: @t[:account_type]) if @t[:account_type]
      qable.each do |ba|
        data[ba.merchant_id] += ba.balance
      end

      halt_ok data: data
    end

    # 查询商户所有账户的汇总余额
    get '/summary' do
      privs_required! params[:merchant_id], 'Bill/r'

      halt_ok data: BalanceAccount.where(merchant_id: params[:merchant_id]).map(&:balance).inject(&:+)
    end

    put '/?' do
      privs_required! params[:merchant_id], 'Merchant/u'

      ts = Time.current
      params[:account_type] ||= 1
      qdoc = { merchant_id: params[:merchant_id], account_type: params[:account_type] }
      qdoc.merge!({ trans_out: params[:trans_out] }) if params[:trans_out].present?

      BalanceAccount.where(qdoc).find_one_and_update(
        {
          :$setOnInsert => {created_at: ts},
          :$inc => {balance: 0},
          :$set => {updated_at: ts}.merge(@t.slice(:allow_withdraw, :auto_withdraw, :withdraw_limit, :manual_withdraw))
        },
        :upsert => true,
        :return_document => :after
      )

      halt_ok
    end

    # 默认查询这个商户第一个账户结余的log
    get '/history' do
      privs_required! params[:merchant_id], 'Bill/r'

      qdoc = params.slice('biz_id', 'biz_type') + {trade_at: params_time_range}

      ba = BalanceAccount.where(merchant_id: params[:merchant_id]).first
      halt_ok data: ba ? page(ba.balance_logs.where(qdoc).desc(:id)) : []
    end

    # 查询某个账户的基本信息
    get '/:ba_id/account' do |ba_id|
      privs_required! params[:merchant_id], 'Bill/r'

      ba = BalanceAccount.find(ba_id)
      halt_ok data: ba
    end

    # 查询某个账户的log
    get '/:ba_id/history' do |ba_id|
      privs_required! params[:merchant_id], 'Bill/r'

      qdoc = params.slice('biz_id', 'biz_type') + {trade_at: params_time_range}

      ba = BalanceAccount.find(ba_id)
      halt_ok data: page(ba.balance_logs.where(qdoc).desc(:id))
    end

    # 批量更新某个平台商户下入驻商户account_type为1的余额
    post '/batch_update_tenant_balance' do
      pm = Merchant.find(params[:merchant_id])
      halt_err :not_platform unless pm.platform_merchant?

      errs = []
      idx = 0
      CSV.foreach(@t[:csv_file][:tempfile], encoding: "GBK:UTF-8") do |row|
        if idx == 0
          idx += 1
          next
        end
        begin
          m = Merchant.find(row[0].sub('`', ''))
        rescue
          errs << "第#{ idx }行找不到商户"
          idx += 1
          next
        end
        balance = BalanceAccount.find_or_create_by!(merchant_id: m.id, account_type: 1).balance
        if balance != 0
          doc = {
            platform_merchant_id: pm.id,
            payer_merchant_id: m.id,
            payee_merchant_id: pm.id,
            payer_merchant_info: m.basic_info,
            payee_merchant_info: pm.basic_info,
            amount: balance,
            transfer_type: 'batch_update_tenant_balance',
            voucher: nil,
            remarks: 'batch_update_tenant_balance',
            op_user_id: 1
          }
          tr = InternalTransfer.create!(doc)
          #转出金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       -tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payer_merchant_id],
            account_type: 1
          )
          # 转入金额
          BalanceAccount.log(
            biz_id:       tr.id,
            biz_type:     7,
            amount:       tr.amount,
            trade_at:     tr.created_at,
            merchant_id:  tr[:payee_merchant_id],
            account_type: 1,
          )
          tr.update status: true
        end
        idx += 1
        if idx > 1000
          errs << '不能超过1000行数据，第1000行数据往下不再执行，请再次提交'
          break
        end
      end
      errs.empty? ? halt_ok : halt_err(msg: errs)
    end

  end
end
