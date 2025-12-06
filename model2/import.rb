module Ns
  class Import
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:Import) }
    field :total, type: Integer
    field :succ_num, type: Integer, default: 0
    field :fail_num, type: Integer, default: 0
    field :status, type: String, default: 'new' # %w(new pending succ fail ex)
    field :subject, type: String # 导入的类型
    field :merchant_id, type: String # 关联的商户id

    index status: 1, updated_at: 1

    has_many :merchant_imports, class_name: 'Ns::Job::MerchantImport'
    # has_many :hll_merchant_imports, class_name: 'Ns::Job::HllMerchantImport'
    has_many :bank_card_imports, class_name: 'Ns::Job::BankCardImport'

    class << self

      def check_merchant_csv_new file, import_type, parent_ids
        idx = 0
        err = []
        res = []
        CSV.foreach(file, encoding: "GBK:UTF-8") do |row|
          if row.length != 16
            err = ["csv格式不对，请按照模板填写"]
            break
          end
          if idx > 2000
            err = ["csv数据太大，不能超过2000条"]
            break
          end
          if idx != 0
            # uname_reg = /^((([a-zA-Z0-9]|[._]){1,10})|(([a-zA-Z0-9]|[._]){12,20}))$/
            # pwd_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
            cust_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
            idcard_reg = /^([a-zA-Z0-9]){1,18}$/
            unless row[0].in?(parent_ids)
              err << "第#{ idx }行父级商户编号不存在"
            end
            unless row[1].to_s.empty? || cust_reg.match(row[1])
              err << "第#{ idx }行自定义商户编号格式错误，可以不填，最多20位，由数字、字母_.组成"
            end
            unless row[2].to_i.in?([1,2,3])
              err << "第#{ idx }行营业类型错误，无此营业类型"
            end
            if row[3].to_s.strip.empty?
              err << "第#{ idx }行商户简称不可为空"
            end
            if row[2].to_i == 1 && row[4].to_s.strip.empty?
              err << "第#{ idx }行公司名称必填"
            end
            unless row[9].to_s.empty? || PasswordRegexp.match(row[9])
              err << "第#{ idx }行密码格式错误，只能是字母+数字+特殊字符(@$!%*#?&_.)的组合，介于8-20位之间"
            end
            unless row[10].downcase.in?(['yes', 'no'])
              err << "第#{ idx }行开通分销易，只能是yes/YES或者no/NO"
            end
            if import_type == 'user_name'
              unless UserNameRegexp.match(row[8])
                err << "第#{ idx }行用户名格式错误，必须是6位以上20位以下纯字母或字母+数字的组合"
              end
            else
              unless PhoneRegexp.match(row[8])
                err << "第#{ idx }行手机号格式错误"
              end
            end
            # unless idcard_reg.match(row[7])
            #   err << "第#{ idx }行身份证格式错误"
            # end

            if err.empty?
              res << row
            end
          end
          idx += 1
        end
        [err, res]
      end

      def check_merchant_csv file, parent_ids
        idx = 0
        err = []
        res = []
        CSV.foreach(file, encoding: "GBK:UTF-8") do |row|
          # 后面是租赁e那边的数据
          if row.length != 19 && row.length != 21
            err = ["csv格式不对，请按照模板填写"]
            break
          end
          if idx > 2000
            err = ["csv数据太大，不能超过2000条"]
            break
          end
          if idx != 0
            # uname_reg = /^((([a-zA-Z0-9]|[._]){1,10})|(([a-zA-Z0-9]|[._]){12,20}))$/
            # pwd_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
            cust_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
            idcard_reg = /^([a-zA-Z0-9]){1,18}$/
            unless row[0].to_s.empty? || UserNameRegexp.match(row[0])
              err << "第#{ idx }行用户名格式错误，必须是6位以上纯字母或字母+数字的组合"
            end
            unless row[1].to_s.empty? || PasswordRegexp.match(row[1])
              err << "第#{ idx }行密码格式错误，只能是字母+数字+特殊字符(@$!%*#?&_.)的组合，介于8-20位之间"
            end
            unless row[2].in?(parent_ids)
              err << "第#{ idx }行父级商户编号不存在"
            end
            unless row[5].to_s.empty? || cust_reg.match(row[5])
              err << "第#{ idx }行自定义商户编号格式错误，可以不填，最多20位，由数字、字母_.组成"
            end
            unless row[4].to_i.in?([1,2,3])
              err << "第#{ idx }行营业类型错误，无此营业类型"
            end
            unless row[11].downcase.in?(['yes', 'no'])
              err << "第#{ idx }行开通分销易，只能是yes/YES或者no/NO"
            end
            # unless idcard_reg.match(row[7])
            #   err << "第#{ idx }行身份证格式错误"
            # end
            if row[4].to_i == 1 && row[8].to_s.strip.empty?
              err << "第#{ idx }行公司名称必填"
            end

            if err.empty?
              # row << parent_ids.last
              res << row
            end
          end
          idx += 1
        end
        [err, res]
      end

      def check_merchant_xlsx_new file, import_type, parent_ids
        idx = 0
        err = []
        res = []
        # CSV.foreach(file, encoding: "GBK:UTF-8") do |row|
        workbook = Roo::Spreadsheet.open(file.path)
        worksheets = workbook.sheets
        worksheets.each do |worksheet|
          workbook.sheet(worksheet).each do |r|
            row = r.map { |cell| cell.class.to_s == 'Float' ? cell.to_i.to_s : cell.to_s }

            if row.length != 16
              err = ["导入格式不对，请按照模板填写"]
              break
            end
            if idx > 2000
              err = ["导入数据太大，不能超过2000条"]
              break
            end
            if idx != 0
              # uname_reg = /^((([a-zA-Z0-9]|[._]){1,10})|(([a-zA-Z0-9]|[._]){12,20}))$/
              # pwd_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
              cust_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
              idcard_reg = /^([a-zA-Z0-9]){1,18}$/
              unless row[0].in?(parent_ids)
                err << "第#{ idx }行父级商户编号不存在"
              end
              unless row[1].to_s.empty? || cust_reg.match(row[1])
                err << "第#{ idx }行自定义商户编号格式错误，可以不填，最多20位，由数字、字母_.组成"
              end
              unless row[2].to_i.in?([1,2,3])
                err << "第#{ idx }行营业类型错误，无此营业类型"
              end
              if row[3].to_s.strip.empty?
                err << "第#{ idx }行商户简称不可为空"
              end
              if row[2].to_i == 1 && row[4].to_s.strip.empty?
                err << "第#{ idx }行公司名称必填"
              end
              unless row[9].to_s.empty? || PasswordRegexp.match(row[9])
                err << "第#{ idx }行密码格式错误，只能是字母+数字+特殊字符(@$!%*#?&_.)的组合，介于8-20位之间"
              end
              unless row[10].downcase.in?(['yes', 'no'])
                err << "第#{ idx }行开通分销易，只能是yes/YES或者no/NO"
              end
              if import_type == 'user_name'
                unless UserNameRegexp.match(row[8])
                  err << "第#{ idx }行用户名格式错误，必须是6位以上20位以下纯字母或字母+数字的组合"
                end
              else
                unless PhoneRegexp.match(row[8])
                  err << "第#{ idx }行手机号格式错误"
                end
              end
              # unless idcard_reg.match(row[7])
              #   err << "第#{ idx }行身份证格式错误"
              # end

              if err.empty?
                res << row
              end
            end
            idx += 1
          end
        end
        [err, res]
      end

      def check_merchant_xlsx file, parent_ids
        idx = 0
        err = []
        res = []
        # CSV.foreach(fil
        workbook = Roo::Spreadsheet.open(file.path)
        worksheets = workbook.sheets
        worksheets.each do |worksheet|
          workbook.sheet(worksheet).each do |r|
            row = r.map { |cell| cell.class.to_s == 'Float' ? cell.to_i.to_s : cell.to_s }

            # 后面是租赁e那边的数据
            if row.length != 19 && row.length != 21
              err = ["导入格式不对，请按照模板填写"]
              break
            end
            if idx > 2000
              err = ["导入数据太大，不能超过2000条"]
              break
            end
            if idx != 0
              # uname_reg = /^((([a-zA-Z0-9]|[._]){1,10})|(([a-zA-Z0-9]|[._]){12,20}))$/
              # pwd_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
              cust_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
              idcard_reg = /^([a-zA-Z0-9]){1,18}$/
              unless row[0].to_s.empty? || UserNameRegexp.match(row[0])
                err << "第#{ idx }行用户名格式错误，必须是6位以上纯字母或字母+数字的组合"
              end
              unless row[1].to_s.empty? || PasswordRegexp.match(row[1])
                err << "第#{ idx }行密码格式错误，只能是字母+数字+特殊字符(@$!%*#?&_.)的组合，介于8-20位之间"
              end
              unless row[2].in?(parent_ids)
                err << "第#{ idx }行父级商户编号不存在"
              end
              unless row[5].to_s.empty? || cust_reg.match(row[5])
                err << "第#{ idx }行自定义商户编号格式错误，可以不填，最多20位，由数字、字母_.组成"
              end
              unless row[4].to_i.in?([1,2,3])
                err << "第#{ idx }行营业类型错误，无此营业类型"
              end
              unless row[11].downcase.in?(['yes', 'no'])
                err << "第#{ idx }行开通分销易，只能是yes/YES或者no/NO"
              end
              # unless idcard_reg.match(row[7])
              #   err << "第#{ idx }行身份证格式错误"
              # end
              if row[4].to_i == 1 && row[8].to_s.strip.empty?
                err << "第#{ idx }行公司名称必填"
              end

              if err.empty?
                # row << parent_ids.last
                res << row
              end
            end
            idx += 1
          end
        end
        [err, res]
      end

      # def check_hll_merchant_csv file, m
      #   parent_ids = m.descendant_ids << m.id
      #   idx = 0
      #   err = []
      #   res = []
      #   idcard_nums = []
      #   CSV.foreach(file, encoding: "GBK:UTF-8") do |row|
      #     if row.length != 7
      #       err = ["csv格式不对，请按照模板填写"]
      #       break
      #     end
      #     if idx > 2000
      #       err = ["csv数据太大，不能超过2000条"]
      #       break
      #     end
      #     if idx != 0
      #       cust_reg = /^([a-zA-Z0-9]|[._]){1,20}$/
      #       unless row[0].in?(parent_ids)
      #         err << "第#{ idx }行父级商户编号不存在"
      #       end
      #       unless row[1].to_s.empty? || cust_reg.match(row[1])
      #         err << "第#{ idx }行自定义商户编号格式错误，可以不填，最多20位，由数字、字母_.组成"
      #       end
      #       if m.descendants.where('owner.idcard_num' => row[4]).first.present?
      #         err << "第#{ idx }行身份证号已经存在"
      #       end
      #       if idcard_nums.include?(row[4])
      #         # 当前文件中也需检测是否有重复
      #         err << "第#{ idx }行身份证号已经存在"
      #       else
      #         # 存起来待同一个文件中的其他数据验证
      #         idcard_nums << row[4]
      #       end

      #       if err.empty?
      #         row << parent_ids.last
      #         res << row
      #       end
      #     end
      #     idx += 1
      #   end
      #   [err, res]
      # end

      def check_bank_card_xlsx file, desc_ids
        idx = 0
        err = []
        res = []
        workbook = Roo::Spreadsheet.open(file.path)
        worksheets = workbook.sheets
        worksheets.each do |worksheet|
          workbook.sheet(worksheet).each do |r|
            row = r.map { |cell| cell.class.to_s == 'Float' ? cell.to_i.to_s : cell.to_s }

            # 19位是租赁e那边的数据
            if row.length != 8
              err = ["导入列数不对，请按照模板填写"]
              break
            end
            if idx > 2000
              err = ["导入数据太大，不能超过2000条"]
              break
            end
            if idx != 0
              idcard_reg = /^([a-zA-Z0-9]){1,18}$/
              if row[0].to_s.empty? || row[0].length != 16 || !row[0].in?(desc_ids)
                err << "第#{ idx }行编名格式错误，必须是16位纯字母，或者不属于该平台"
              end
              if row[1].to_s.empty? || !row[1].in?(['个人', '企业'])
                err << "第#{ idx }行类型格式错误，只能是：个人/企业"
              end
              if row[2].to_s.empty?
                err << "第#{ idx }行银行名称不能为空"
              end
              if row[3].to_s.empty?
                err << "第#{ idx }行银行卡号不能为空"
              end
              if row[4].to_s.empty? || !PhoneRegexp.match(row[4])
                err << "第#{ idx }行银行卡绑定手机格式错误"
              end
              if row[5].to_s.empty?
                err << "第#{ idx }行持卡人姓名不能为空"
              end
              if row[6].to_s.empty? || idcard_reg.match(row[7])
                err << "第#{ idx }行持卡人身份证号格式错误"
              end
              if row[7].to_s.empty? || !row[7].in?(['是', '否'])
                err <<"第#{ idx }行设置为分销易默认转账账号格式错误，只能是：是/否"
              end

              if err.empty?
                res << row
              end
            end
            idx += 1
          end
        end
        [err, res]
      end

    end

  end
end
