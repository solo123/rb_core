module Ns
  class Job
    class BankCardImport < self

      field :row_index, type: Integer
      field :row, type: Array

      belongs_to :import

      index import_id: 1

      def perform!
        m = Merchant.find(row[0])
        if row_index == 1
          import.update(status: 'pending')
        end
        doc = {
          merchant_id: row[0],
          account_type: (row[1] == '个人' ? 0 : 1),
          bank_name: row[2],
          account_num: row[3],
          contact_mobile: row[4],
          owner_name: row[5],
          idcard_num: row[6],
        }
        bc = BankCard.create! doc
        if row[7] == '是'
          # 设置为分销易默认转账账号
          doc = CmbcUtils.bind(m, bc.id, '1')
          if doc[:resp_doc]['respCode'] == '0000'
            job_succ
          else
            job_fail('fail', doc[:resp_doc])
          end
        else
          job_succ
        end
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