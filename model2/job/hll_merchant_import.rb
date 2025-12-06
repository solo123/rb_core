module Ns
  class Job
    class HllMerchantImport < self

      field :row_index, type: Integer
      field :row, type: Array

      belongs_to :import

      index import_id: 1

      def perform!
        if row_index == 1
          import.update(status: 'pending')
        end
        mch_doc = {
          platform_merchant_id: row.last,
          parent_id: row[0],
          partner_mch_id: row[1],
          license_type: 3,
          business: {
            short_name: row[2],
            scene: [],
            service_call: '',
            area_code: '',
            province: '',
            urbn: '',
            area: '',
            address: ''
          },
          owner: {
            idcard_num: row[4],
            idcard_type: 1,
            mobile: row[5].to_s,
            name: row[3]
          },
          note: ''
        }
        mch_doc[:role_id] = 5
        mch_doc[:role_template_id] = row[6].to_i
        mch = TenantMerchant.create! mch_doc

        # 自动开通分销易帐户
        if mch.cmbc_setup_account_condition?
          CmbcUtils.test001(mch)
        end
        # 更新商户分销易资料
        if mch.tenant_merchant? && (t = mch.platform_merchant.dig(:cmbc_config, :ecp_bank_branch)).present?
          mch.update 'cmbc_info.ecp_bank_branch' => t
        end
        # 用手机号注册用户
        user = User::CustomerUser.where(mobile: row[5].to_s).first
        if user.blank?
          user = User::CustomerUser.create!({ mobile: row[5].to_s, curr_merchant_id: mch.id, real_name: row[3] }.compact_blank)
        else
          user.update(curr_merchant_id: mch.id, real_name: row[3])
        end
        rt = RoleTemplate.find(mch[:role_template_id])
        MerchantUserBinding.create! merchant_id: mch.id, user_id: user.id, name: rt.name, codes: rt.codes
        # Job::NoticeSms.make_job({ mobile: user.mobile, notice_type: 4, merchant_id: mch.id })
        mch.send_notice

        job_succ
      end

      def _update_status(status, debug_doc)
        r = {status: status, debug: debug_doc}.time_elapsed!(self)
        update r
        if status == 'succ'
          import.update(succ_num: import.succ_num + 1)
        else
          import.update(fail_num: import.fail_num + 1)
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