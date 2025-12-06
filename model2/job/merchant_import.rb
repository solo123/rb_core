module Ns
  class Job
    class MerchantImport < self

      field :row_index, type: Integer
      field :row, type: Array

      belongs_to :import

      index import_id: 1

      def perform!
        if import.try(:import_type).present?
          perform_new
        else
          perform_old
        end
      end

      def perform_new
        m = Merchant.find(import.merchant_id)
        pm_id = m.tenant_merchant? ? m.platform_merchant_id : m.id
        if row_index == 1
          import.update(status: 'pending')
        end
        mch_doc = {
          platform_merchant_id: pm_id,
          parent_id: row[0],
          partner_mch_id: row[1],
          license_type: row[2].to_i,
          business_type: row[11].true?,
          business: {
            short_name: row[3],
            scene: [],
            service_call: '',
            area_code: '',
            province: row[12],
            urbn: row[13],
            area: row[14],
            address: row[15],
          },
          owner: {
            idcard_num: row[7],
            idcard_type: 1,
            mobile: (import.import_type.to_s == 'mobile' ? row[8].to_s : ''),
            name: row[6]
          },
          note: ''
        }
        if row[2].to_i == 1 || row[2].to_i == 2
          mch_doc.merge!({
            corporate: {
              full_name: row[4],
              license_num: row[5]
            }
          })
        end
        mch_doc[:role_id] = import.role_id
        mch = TenantMerchant.create! mch_doc
        if import.import_type == 'user_name'
          # 用户名注册
          pm_mc = MerchantConfig.find_by(merchant_id: import.merchant_id)
          user = User::CustomerUser.where(user_name: pm_mc[:user_name_prefix].to_s + row[8]).first_update_or_create!(password: (row[9].presence || 'pooul888'), curr_merchant_id: mch.id)
          MerchantUserBinding.create! merchant_id: mch.id, user_id: user.id, is_admin: true
        else
          # 手机号注册
          user = User::CustomerUser.where(mobile: row[8]).first
          if user.blank?
            user = User::CustomerUser.create!({ mobile: row[8], password: row[9], curr_merchant_id: mch.id })
          else
            user.update(curr_merchant_id: mch.id, password: row[9])
          end
          MerchantUserBinding.create! merchant_id: mch.id, user_id: user.id, is_admin: true
          mch.send_notice
        end

        # 订单收银台子账号
        if mch.ddsyt_setup_account_condition? && row[10].downcase == 'yes'
          DdsytUtils.open_acc(mch)
          if (t = mch.platform_merchant.dig(:ddsyt_config, :ecp_bank_branch)).present?
            mch.update 'ddsyt_info.ecp_bank_branch' => t
          end
        end
        # 直销账簿子账号
        if mch.zxzb_setup_account_condition? && row[10].downcase == 'yes'
          ZxzbUtils.open_acc(mch)
          if (t = mch.platform_merchant.dig(:zxzb_config, :ecp_bank_branch)).present?
            mch.update 'zxzb_info.ecp_bank_branch' => t
          end
        end
        # 自动开通分销易帐户
        if mch.cmbc_setup_account_condition? && row[10].downcase == 'yes'
          CmbcUtils.test001(mch)
          if (t = mch.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
            mch.update 'cmbc_info.ecp_bank_branch' => t
          end
        end

        job_succ
      end

      def perform_old
        m = Merchant.find(import.merchant_id)
        pm_id = m.tenant_merchant? ? m.platform_merchant_id : m.id
        if row_index == 1
          import.update(status: 'pending')
        end
        mch_doc = {
          platform_merchant_id: pm_id,
          parent_id: row[2],
          partner_mch_id: row[5],
          license_type: row[4].to_i,
          business_type: row[14].true?,
          business: {
            short_name: row[3],
            scene: [],
            service_call: '',
            area_code: '',
            province: row[15],
            urbn: row[16],
            area: row[17],
            address: row[18],
          },
          owner: {
            idcard_num: row[7],
            idcard_type: 1,
            mobile: row[10].to_s,
            name: row[6]
          },
          note: ''
        }
        if row[4].to_i == 1 || row[4].to_i == 2
          mch_doc.merge!({
            corporate: {
              full_name: row[8],
              license_num: row[9]
            }
          })
        end
        # if row.length == 14
        #   # mch_doc.merge!({
        #   #   cmbc_yq: {
        #   #     virtual_num: row[12],
        #   #     virtual_ac_no: row[13],
        #   #     old_merchant_id: row[14]
        #   #   }.compact
        #   # })
        #   mch_doc.merge!({ cmbc_yq: { virtual_ac_no: row[12] } })
        # end
        mch_doc[:role_id] = row[13].present? ? row[13].to_i : 5
        mch = TenantMerchant.create! mch_doc
        if row[0].to_s.strip != '' && row[1].to_s.strip != '' && row[12] != 'yes'
          # row[12] == 'yes' 的情况，需要走后面的逻辑创建用户
          user = User::CustomerUser.create!({ user_name: row[0], password: (row[1].presence || 'pooul888'), curr_merchant_id: mch.id })
          MerchantUserBinding.create! merchant_id: mch.id, user_id: user.id, is_admin: true
        end

        # 订单收银台子账号
        if mch.ddsyt_setup_account_condition? && row[11].downcase == 'yes'
          DdsytUtils.open_acc(mch)
          if (t = mch.platform_merchant.dig(:ddsyt_config, :ecp_bank_branch)).present?
            mch.update 'ddsyt_info.ecp_bank_branch' => t
          end
        end
        # 直销账簿子账号
        if mch.zxzb_setup_account_condition? && row[11].downcase == 'yes'
          ZxzbUtils.open_acc(mch)
          if (t = mch.platform_merchant.dig(:zxzb_config, :ecp_bank_branch)).present?
            mch.update 'zxzb_info.ecp_bank_branch' => t
          end
        end
        # 自动开通分销易帐户
        if mch.cmbc_setup_account_condition? && row[11].downcase == 'yes'
          CmbcUtils.test001(mch)
          if (t = mch.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
            mch.update 'cmbc_info.ecp_bank_branch' => t
          end
        end
        if row[12] == 'yes'
          # 用手机号注册用户
          user = User::CustomerUser.where(mobile: row[10].to_s).first
          if user.blank?
            user = User::CustomerUser.create!({ user_name: row[0], mobile: row[10].to_s, curr_merchant_id: mch.id, real_name: row[6] }.compact_blank)
          else
            user.update(curr_merchant_id: mch.id, real_name: row[6])
          end
          MerchantUserBinding.create! merchant_id: mch.id, user_id: user.id, is_admin: true
          # Job::NoticeSms.make_job({ mobile: user.mobile, notice_type: 5, platform_short_name: mch.platform_merchant[:business][:short_name], user_name: user.mobile })
          # Job::NoticeSms.make_job({ mobile: user.mobile, notice_type: 4, merchant_id: mch.id })
          mch.send_notice
        elsif mch.cmbc_yq_account_condition? && row[12].present?
          # 自动开通智能账簿帐户
          CmbcUtils.test007(mch, row[12])
        end
        # 更新商户智能账簿资料
        # if mch.tenant_merchant? && (t = mch.platform_merchant.dig(:yq_config, :acnt_name)).present?
        #   mch.update 'cmbc_yq.virtual_name' => t
        # end

        # # 租赁e的数据，要自动生成账单
        # if row.length == 20
        #   periods = row[15].to_i
        #   pay_fee = row[16].to_i
        #   risk_margin = row[14].to_i
        #   mch.update!(rent_data: {
        #     periods: periods,
        #     pay_fee: pay_fee,
        #     risk_margin: risk_margin,
        #   })
        #   # 生成每期账单
        #   fee = (pay_fee * 100 / periods).round(0).to_i
        #   repay_periods = Array.new(periods - 1, fee)
        #   repay_periods << (pay_fee - repay_periods.inject(0){ |sum, f| sum + f }) # 最后一期账单金额是减出来的
        #   start_at = row[18].to_date
        #   expire_at = row[19].to_date
        #   periods.times do |i|
        #     # 创建账单
        #     CreditOrder.create!({
        #       merchant_id: mch.id,
        #       total_fee: repay_periods[i],
        #       start_at: start_at,
        #       expire_at: expire_at,
        #       body: row[17],
        #     })
        #     # 更新start_at和expire_at
        #     start_at = start_at + 1.month
        #     expire_at = expire_at + 1.month
        #   end
        # end

        job_succ
      end

      def _update_status(status, debug_doc)
        r = {status: status, debug: debug_doc}.time_elapsed!(self)
        update r
        if status == 'succ'
          import.inc(succ_num: 1)
        else
          import.inc(fail_num: 1)
        end
        update_import_status
      end

      def update_import_status
        if row_index >= import.total
          import.update(status: 'succ')
        end
      end

    end
  end
end