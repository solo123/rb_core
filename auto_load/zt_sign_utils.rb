# frozen_string_literal: true

module Ns
  module ZtSignUtils

    module_function

    def ztfz_sign data, m = nil
      if m.present?
        pm = m.tenant_merchant? ? m.platform_merchant : m
        mc = pm.merchant_config
      else
        mc = {}
      end
      doc = {
        str: data.to_json,
        id: mc[:zt_platmerid].present? ? mc[:merchant_id] : 'pooul_ztfz.pfx',
        # id: 'test_ztfz.pfx',
        pwd: mc[:zt_platmerid].present? ? mc[:zt_platpwd] : 'Gogo0529'
      }
      url = MyEnv.config[:java_tool_domain] + '/api/zt/sign'
      response = HTTParty.post(url, body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
    end

    def ztfz_encrypt data
      doc = {
        str: data.to_json
      }
      url = MyEnv.config[:java_tool_domain] + '/api/zt/encrypt'
      response = HTTParty.post(url, body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
    end

    def ztfz_decrypt str, m = nil
      if m.present?
        pm = m.tenant_merchant? ? m.platform_merchant : m
        mc = pm.merchant_config
      else
        mc = {}
      end
      doc = {
        str: str,
        id: mc[:zt_platmerid].present? ? mc[:merchant_id] : 'pooul_ztfz.pfx',
        # id: 'test_ztfz.pfx',
        pwd: mc[:zt_platmerid].present? ? mc[:zt_platpwd] : 'Gogo0529'
      }
      url = MyEnv.config[:java_tool_domain] + '/api/zt/decrypt'
      response = HTTParty.post(url, body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
    end

    def ztfz_verify data, sign
      data = data.to_json unless data.is_a? String
      doc = {
        str: data,
        sign: sign
      }
      url = MyEnv.config[:java_tool_domain] + '/api/zt/verify'
      response = HTTParty.post(url, body: doc.to_json, headers: { 'content-Type' => 'application/json' }).parsed_response
    end

    # 上传图片
    def upload fname, m = nil
      if m.present?
        pm = m.tenant_merchant? ? m.platform_merchant : m
        mc = pm.merchant_config
      else
        mc = {}
      end
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/public/imageUpload.do' # 测试环境
      # url = 'https://www.umbpay.cn/cmsmeraccess/public/imageUpload.do' # 生产环境

      file = MyEnv.config[:qiniu_url] + '/' + fname
      # file_size = Net::HTTP.get_response(URI.parse(file)).to_hash['content-length'][0].to_i
      # return { ret: false, key: '图片太大，不能超过500kb' } if (file_size / 1024).to_i > 500
      imgs = Base64.encode64(open(file){ |f| f.read }).gsub(/\n/, '')
      data = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        trancode: 'CMS003',
        trantime: Time.now.strftime('%Y%m%d%H%M%S'),
        img: imgs[-50..-1]
      }
      sign = ztfz_sign(data, m)
      d = ztfz_encrypt({ sign: sign, data: data.to_json })
      doc = {
        imgs: imgs,
        data: d
      }
      # response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' }, timeout: 2)
      # resp = ztfz_decrypt(response.body)
      # r = JSON.parse(resp).deep_symbolize_keys
      # ret = JSON.parse(r[:data]).deep_symbolize_keys
      # if ret[:respCode] == 'C000000000'
      #   { ret: true, key: ret[:pictureid] }
      # else
      #   { ret: false, key: ret[:respMsg] }
      # end
    end

    def get_zt_img m, img_field
      # img_fields = [
      #   'business.store_img',
      #   'business.cashierdesk_img',
      #   'business.storeinside_img',
      #   'corporate.license_img',
      #   'owner.idcard_front_img',
      #   'owner.idcard_back_img',
      #   'owner.handheld_idcard_img',
      #   'operator.idcard_front_img',
      #   'operator.idcard_back_img',
      #   'controller.idcard_front_img',
      #   'controller.idcard_back_img',
      # ]
      field = img_field.split('.').map(&:to_sym)
      val = m.dig(*field)
      if val.present?
        qn = QiniuNotify.where(key: val).desc(:_id).first # 有些人上传过多次，会有多个同样的key创建，需要取倒数第一个
        return qn[:zt_key]
      end
      return nil
    end

    # 压缩zip并提交至中投
    def zip_to_zt m
      url = 'https://www.umbpay.cn/cmsmeraccess/public/imageUpload.do' # 生产环境
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config

      app_raise :controller_idcard_front_img_blank if m.dig(:controller, :idcard_front_img).blank?
      file1 = MyEnv.config[:qiniu_url] + '/' + m.dig(:controller, :idcard_front_img)
      path1 = '/tmp/controller_front_' + m.id.to_s
      open(file1) { |u| File.open(path1, 'wb') { |f| f.write(u.read) } }
      app_raise :controller_idcard_back_img_blank if m.dig(:controller, :idcard_back_img).blank?
      file2 = MyEnv.config[:qiniu_url] + '/' + m.dig(:controller, :idcard_back_img)
      path2 = '/tmp/controller_back_' + m.id.to_s
      open(file2) { |u| File.open(path2, 'wb') { |f| f.write(u.read) } }

      file = '/tmp/controller_' + m.id.to_s
      FileUtils.rm_rf(file) if File.exist?(file)
      Archive::Zip.archive(file, [path1, path2])

      imgs = Base64.encode64(open(file){ |f| f.read }).gsub(/\n/, '')
      data = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        trancode: 'CMS003',
        trantime: Time.now.strftime('%Y%m%d%H%M%S'),
        img: imgs[-50..-1]
      }
      sign = ztfz_sign(data, m)
      d = ztfz_encrypt({ sign: sign, data: data.to_json })
      doc = {
        imgs: imgs,
        data: d
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      r = JSON.parse(resp).deep_symbolize_keys
      ret = JSON.parse(r[:data]).deep_symbolize_keys
      FileUtils.rm_rf(file)
      if ret[:respCode] == 'C000000000'
        ret[:pictureid]
      else
        Debug.log(title: 'zip_upload_err', ret: ret)
        app_raise :zip_upload_err
      end
    end

    # 提交进件
    def zt_sign_one m
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      # url = 'https://test2.umbpay.com.cn/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS013',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      # 20220401 中投发布后，会影响进件
      address_com = {
        provinceCode: m.business[:area_code].to_s[0, 2] + '0000',
        cityCode: m.business[:area_code].to_s[0, 4] + '00',
        districtCode: m.business[:area_code].to_s[0, 6],
        address: m.business[:address].to_s,
      }
      body = {
        customertype: (m.license_type == 1 ? '2' : (m.license_type == 2 ? '1' : '3')), # 1 个体工商户 2 企业商户 3 小微商户
        corname: (m.license_type == 3 ? m.dig(:owner, :name) : m.dig(:corporate, :full_name)), # 商户名称
        shortname: m.dig(:business, :short_name), # 商户简称
        # address: m.business[:province].to_s + m.business[:urbn].to_s + m.business[:area].to_s + m.business[:address].to_s, # 商户地址
        registeraddress: address_com, # 注册地址
        managementaddress: address_com, # 经营地址
        phone: m.dig(:owner, :mobile), # 联系人手机 个体工商户和小微必输
        email: m.dig(:owner, :email), # 联系人邮箱 小微必输
        serverurl: MyEnv.https_prefix + '/web/notifies/zt_sign_one_cb', # 服务器通知地址
      }.compact_blank
      if m.license_type == 1
        # 企业
        body[:merinfos] = {
          businesslicensetype: '101', # 证件类型，默认101 101 营业执照 X 其他
          businesslicenseno: m.dig(:corporate, :license_num), # 营业执照编号
          businesslicensevalidbegin: m.dig(:corporate, :preriod).to_a[0]&.gsub('-', ''), # 营业执照有效期开始
          businesslicensevalid: m.dig(:corporate, :preriod).to_a[1]&.gsub('-', ''), # 营业执照有效期
          businesslicensephoto: get_zt_img(m, 'corporate.license_img'), # 营业执照照片
          operatorname: m.dig(:operator, :name), # 经办人姓名
          operatoreidtype: m.dig(:operator, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:operator, :idcard_type).to_s), # 经办人证件类型
          operatormobile: m.dig(:operator, :mobile), # 经办人电话
          operatoremail: m.dig(:operator, :email), # 经办人邮箱
          operatoreid: m.dig(:operator, :idcard_num), # 经办人身份证号
          operatoreaddr: m.dig(:operator, :address), # 经办人地址，输入身份证上的地址
          operatoreidvalidbegin: m.dig(:operator, :preriod).to_a[0]&.gsub('-', ''), # 经办人身份证有效期开始
          operatoreidvalid: m.dig(:operator, :preriod).to_a[1]&.gsub('-', ''), # 经办人身份证有效期
          operatoreidfrontphoto: get_zt_img(m, 'operator.idcard_front_img'), # 经办人身份证正面照
          operatoreidbackphoto: get_zt_img(m, 'operator.idcard_back_img'), # 经办人身份证背面照
          legalname: m.dig(:owner, :name), # 法人姓名
          legalidtype: m.dig(:owner, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:owner, :idcard_type).to_s), # 法人证件类型
          legalid: m.dig(:owner, :idcard_num), # 法人身份证号
          legaladdr: m.dig(:owner, :address), # 法定代表人地址，输入身份证上的地址
          legalidvalidbegin: m.dig(:owner, :preriod).to_a[0]&.gsub('-', ''), # 法人身份证有效期开始
          legalidvalid: m.dig(:owner, :preriod).to_a[1]&.gsub('-', ''), # 法人身份证有效期
          legalidfrontphoto: get_zt_img(m, 'owner.idcard_front_img'), # 法人身份证正面照
          legalidbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 法人身份证背面照
          controllerinfos: [{
            controlleraddr: m.dig(:controller, :address), # 实际控制人地址，输入身份证上的地址
            controllername: m.dig(:controller, :name), # 实际控制人姓名
            controlleridtype: m.dig(:controller, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:controller, :idcard_type).to_s), # 实际控制人证件类型
            controllerid: m.dig(:controller, :idcard_num), # 实际控制人身份证号
            controlleridvalidbegin: m.dig(:controller, :preriod).to_a[0]&.gsub('-', ''), # 实际控制人身份证有效期开始
            controlleridvalid: m.dig(:controller, :preriod).to_a[1]&.gsub('-', ''), # 实际控制人身份证有效期
            # controlleridfrontphoto: get_zt_img(m, 'controller.idcard_front_img'), # 实际控制人身份证正面照
            # controlleridbackphoto: get_zt_img(m, 'controller.idcard_back_img'), # 实际控制人身份证背面照
          }],
          # controlleridphotozip: get_zt_img(m, 'controller.idcard_img_zip'), # 实际控制人/受益所有人 证件影像压缩文件
          # controlleridphotozip: zip_key, # 实际控制人/受益所有人 证件影像压缩文件
          # franchisedlicencephotozip: get_zt_img(m, 'controller.license_img_zip'), # 专营资质证件影像压缩文件
          storephoto: get_zt_img(m, 'business.store_img'), # 门头照
          storeinsidephoto: get_zt_img(m, 'business.storeinside_img'), # 内部经营照
          holdingbusinesslicensephoto: get_zt_img(m, 'owner.handheld_license_img'), # 法定代表人/经办人于经营场所手持营业执照照片
        }.compact_blank
        # 如果有传zip直接取，没有则帮忙压缩，再取
        if m.dig(:controller, :idcard_img_zip).present?
          body[:merinfos][:controlleridphotozip] = get_zt_img(m, 'controller.idcard_img_zip')
        else
          zip_key = zip_to_zt(m)
          body[:merinfos][:controlleridphotozip] = zip_key
        end
      elsif m.license_type == 2
        # 个体工商户
        body[:merinfos] = {
          businesslicenseno: m.dig(:corporate, :license_num), # 营业执照编号
          businesslicensevalidbegin: m.dig(:corporate, :preriod).to_a[0]&.gsub('-', ''), # 营业执照有效期开始
          businesslicensevalid: m.dig(:corporate, :preriod).to_a[1]&.gsub('-', ''), # 营业执照有效期
          businesslicensephoto: get_zt_img(m, 'corporate.license_img'), # 营业执照照片
          managername: m.dig(:owner, :name), # 经营者姓名
          # managercertype: m.dig(:idcard_type), # 经营者证件类型
          managercertype: m.dig(:owner, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:owner, :idcard_type).to_s), # 经营者证件类型
          managerid: m.dig(:owner, :idcard_num), # 经营者身份证号
          manageraddr: m.dig(:owner, :address), # 经营者地址，输入身份证上的地址
          manageridvalidbegin: m.dig(:owner, :preriod).to_a[0]&.gsub('-', ''), # 经营者身份证有效期开始
          manageridvalid: m.dig(:owner, :preriod).to_a[1]&.gsub('-', ''), # 经营者身份证有效期
          manageridphoto: get_zt_img(m, 'owner.idcard_front_img'), # 经营者身份证正面照
          manageridbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 经营者身份证背面照
          managerhandleidphoto: get_zt_img(m, 'owner.handheld_idcard_img'), # 经营者手持身份证照片
          storephoto: get_zt_img(m, 'business.store_img'), # 店铺门牌照片
          cashierdeskphoto: get_zt_img(m, 'business.cashierdesk_img'), # 收银台照片
          storeinsidephoto: get_zt_img(m, 'business.storeinside_img'), # 店铺内照片
          proofphoto: get_zt_img(m, 'business.proof_img'), # 租赁协议/产权证明/集中经营场所证明照
        }.compact_blank
      else
        # 小微商户
        body[:merinfos] = {
          # responsiblecertype: m.dig(:owner, :idcard_type), # 负责人证件类型
          responsiblecertype: m.dig(:owner, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:owner, :idcard_type).to_s), # 负责人证件类型
          responsibleid: m.dig(:owner, :idcard_num), # 负责人身份证号
          responsibleidaddr: m.dig(:owner, :address), # 负责人地址，输入身份证上的地址
          responsibleidbegin: m.dig(:owner, :preriod).to_a[0]&.gsub('-', ''), # 负责人身份证有效期开始
          responsibleidvalid: m.dig(:owner, :preriod).to_a[1]&.gsub('-', ''), # 负责人身份证有效期
          responsibleidfrontphoto: get_zt_img(m, 'owner.idcard_front_img'), # 负责人身份证正面照
          responsibleidbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 负责人身份证背面照
          storephoto: get_zt_img(m, 'business.store_img'), # 店铺门牌照片
          storeinsidephoto: get_zt_img(m, 'business.storeinside_img'), # 店铺内照片
        }.compact_blank
      end
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        m.partial_update(
          'zt_info.zt_sign_one' => true,
          'zt_info.merid' => ret[:message][:data][:body][:merid],
          'zt_info.acctno' => ret[:message][:data][:body][:acctno],
          'zt_info.one_status' => ret[:message][:data][:body][:status],
        )
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        # data: ret[:message][:data][:body]
      }
    end

    # 绑定结算卡
    def zt_sign_two m, bc
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS012',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: m.dig(:zt_info, :merid), # 二级商户号
        accounttype: (bc.account_type == 0 ? '00' : '01'), # 账户类型 00 对私 01对公
        accountno: bc[:account_num], # 账号
        accountname: bc[:owner_name], # 户名
      }
      if bc.account_type == 0
        body.merge!({
          prebankmobile: bc[:contact_mobile] # 银行预留手机号 对私必输
        })
      else
        body.merge!({
          bankname: bc[:bank_name], # 银行名称 对公必输
          bankcode: bc[:zt_bank_code], # 银行代码 对公必输
          bankpro: bc[:province], # 开户行所在省 不带省字样 对公必输
          bankcity: bc[:urbn], # 开户行所在市 不带市字样 对公必输
        })
      end
      body.compact_blank!
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        m.partial_update(
          'zt_info.zt_sign_two' => true,
          'zt_info.phonetoken' => ret[:message][:data][:body][:phonetoken],
          'zt_info.bind_bank_card_id' => bc.id
        )
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        # data: ret[:message][:data][:body]
      }
    end

    # 中投签约，只需要返回加密后的数据即可
    def zt_sign_three m, weburl
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS014',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S'),
        ztpage: true
      }
      body = {
        merid: m.dig(:zt_info, :merid), # 二级商户号
        weburl: MyEnv.https_prefix + '/front_jumps/to_merchant_detail?merchant_id=' + m.id, # weburl, # 前端返回地址
        serverurl: MyEnv.https_prefix + '/web/notifies/zt_sign_cb', # 服务器通知地址
        phonetoken: m.dig(:zt_info, :phonetoken), # 验证令牌
      }.compact_blank
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      m.partial_update(
        'zt_info.weburl' => weburl,
      )
      ztfz_encrypt(data)
      # {
      #   formatType: 'json',
      #   cryptType: 'cert',
      #   signType: 'cert',
      #   data: ztfz_encrypt(data)
      # }
    end

    # 绑定结算卡验证
    def zt_bankcard_verify m, param
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS016',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      bc = BankCard.find(m.dig(:zt_info, :bind_bank_card_id))
      body = {
        merid: m.dig(:zt_info, :merid), # 二级商户号
        accounttype: (bc.account_type == 0 ? '00' : '01'), # 账户类型 00 对私 01对公
        accountno: bc[:account_num], # 账户
        phonetoken: m.dig(:zt_info, :phonetoken), # 验证令牌 上一步返回
      }
      if bc.account_type == 0
        body.merge!({
          tranamt: '0',
          prebankmobile: bc[:contact_mobile], # 银行预留手机号 对私必填
          phonevercode: param[:phonevercode], # 验证码 对私必填
        })
      else
        body.merge!({
          tranamt: param[:tranamt].to_yuan.to_s, # 对公校验金额，对私填0
        })
      end
      body.compact_blank!
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        m.partial_update(
          'zt_info.verify_bank_card_id' => bc.id
        )
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
      }
    end

    # 开通条码支付
    def zt_open_barcodepay m, param
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS011',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      sys = SysConfig.first
      body = {
        merid: m.dig(:zt_info, :merid), # 二级商户号
        chltype: param[:chltype], # WEIXIN ALI HUABEI UP UPAPP
        mername: (m.license_type == 3 ? ('商户_' + m.dig(:owner, :name)) : m.dig(:corporate, :full_name)), # 商户名称
        aliasname: m.dig(:business, :short_name), # 商户简称
        industryid: param[:industryid],
        wxindustryid: (m.license_type == 3 ? '770' : (m.license_type == 1 ? '758' : '762')),
        servtel: m.dig(:business, :service_call),
        contactname: (m.license_type == 3 ? m.dig(:owner, :name) : m.dig(:operator, :name)),
      }
      # 教培适用的结算规则id
      body[:wxindustryid] = (m.license_type == 3 ? '775' : (m.license_type == 1 ? '756' : '761')) if head[:platmerid] == 'CF2002082754'
      if param[:chltype]['UP'] # UP UPAPP 银联或者银联app
        # 银联不需要特殊参数
      elsif param[:chltype]['WEIXIN'] # WEIXIN 微信
        body.merge!({
          mchid: (mc[:zt_wxmchid].present? ? mc[:zt_wxmchid] : sys.dig(:ztfz, :wxmchid)),
          channelid: (mc[:zt_channelid].present? ? mc[:zt_channelid] : sys.dig(:ztfz, :channelid)),
        })
      else # ALI HUABEI 支付宝
        body.merge!({
          mchid: sys.dig(:ztfz, :alimchid),
          appid: sys.dig(:ztfz, :alipid),
        })
      end
      body.compact_blank!
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        m.partial_update("zt_info.#{ param[:chltype] }" => {
          chlcode: ret[:message][:data][:body][:chlcode],
          chlmerid: ret[:message][:data][:body][:chlmerid]
        })
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        # data: ret[:message][:data][:body]
      }
    end

    # 微信支付配置
    def zt_wxpay_conf m, param
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS015',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      sys = SysConfig.first
      body = {
        merid: m.dig(:zt_info, :merid), # 二级商户号
        chlcode: m.dig(:zt_info, :WEIXIN, :chlcode), # 条码支付开通时返回，取值范围：Qr004、Qr003
        cfgtype: param[:cfgtype], # 配置类型 appid 公众号或小程序appid配置 path 公众号支付目录配置
        cfginfo: param[:cfginfo], # 配置类型为appid时填写appid，配置类型为path时填写支付目录，配置类型为recommend时填写推荐关注的公众号或小程序appid
        mchid: sys.dig(:ztfz, :wxmchid), # 微信银行商户号 开通微信时使用的微信银行商户号
        chlmerid: m.dig(:zt_info, :WEIXIN, :chlmerid), # 微信渠道子商户号 条码支付开通时返回
        subappid: param[:subappid], # 推荐关注配置时选填
        recommendtype: param[:recommendtype], # 推荐关注配置时必填 mp 公众号 mini 小程序
      }
      body.compact_blank!
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        wxpay_conf = m.dig(:zt_info, :wxpay_conf).to_a
        wxpay_conf << param.slice(:cfgtype, :cfginfo, :subappid, :recommendtype).compact_blank
        m.partial_update("zt_info.wxpay_conf" => wxpay_conf)
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        # data: ret[:message][:data][:body]
      }
    end

    # 渠道信息修改
    def change_chninfo merchant, m
      pm = merchant.tenant_merchant? ? merchant.platform_merchant : merchant
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      # url = 'https://test2.umbpay.com.cn/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS018',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: merchant.dig(:zt_info, :merid), # 二级商户号
        chlcode: merchant.dig(:zt_info, m[:chltype].to_sym, :chlcode),
        chltype: m[:chltype],
        servtel: m[:servtel],
      }
      if m[:chltype] == 'ALI'
        body.merge!({
          industryid: m[:industryid],
          appid: '2088702700560993',
        })
      end
      d = { body: body.compact_blank, head: head }
      puts d.to_json
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, merchant) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, merchant)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        # data: ret[:message][:data][:body]
      }
    end

    # 主体信息修改
    def change_merinfo merchant, m
      pm = merchant.tenant_merchant? ? merchant.platform_merchant : merchant
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      # url = 'https://test2.umbpay.com.cn/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      tranflow = (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6)
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: tranflow,
        trancode: 'CMS023',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: merchant.dig(:zt_info, :merid), # 二级商户号
        # serverurl: MyEnv.https_prefix + '/web/notifies/zt_sign_one_cb', # 服务器通知地址
      }
      if merchant[:license_type] == 1
        # 企业
        controllerinfos = {
          controlleraddr: m.dig(:controller, :address), # 实际控制人地址，输入身份证上的地址
          controllername: m.dig(:controller, :name), # 实际控制人姓名
          controlleridtype: (m.dig(:controller, :idcard_type).present? ? m.dig(:controller, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:controller, :idcard_type).to_s) : nil), # 实际控制人证件类型
          controllerid: m.dig(:controller, :idcard_num), # 实际控制人身份证号
          controlleridvalidbegin: m.dig(:controller, :preriod).to_a[0]&.gsub('-', ''), # 实际控制人身份证有效期开始
          controlleridvalid: m.dig(:controller, :preriod).to_a[1]&.gsub('-', ''), # 实际控制人身份证有效期
          # controlleridfrontphoto: get_zt_img(m, 'controller.idcard_front_img'), # 实际控制人身份证正面照
          # controlleridbackphoto: get_zt_img(m, 'controller.idcard_back_img'), # 实际控制人身份证背面照
        }.compact_blank
        body[:merinfos] = {
          # businesslicensetype: '101', # 证件类型，默认101 101 营业执照 X 其他
          # businesslicenseno: m.dig(:corporate, :license_num), # 营业执照编号 不允许修改
          businesslicensevalidbegin: m.dig(:corporate, :preriod).to_a[0]&.gsub('-', ''), # 营业执照有效期开始
          businesslicensevalid: m.dig(:corporate, :preriod).to_a[1]&.gsub('-', ''), # 营业执照有效期
          businesslicensephoto: get_zt_img(m, 'corporate.license_img'), # 营业执照照片
          operatorname: m.dig(:operator, :name), # 经办人姓名
          operatoreidtype: (m.dig(:operator, :idcard_type).present? ? m.dig(:operator, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:operator, :idcard_type).to_s) : nil), # 经办人证件类型
          operatormobile: m.dig(:operator, :mobile), # 经办人电话
          operatoremail: m.dig(:operator, :email), # 经办人邮箱
          operatoreid: m.dig(:operator, :idcard_num), # 经办人身份证号
          operatoreaddr: m.dig(:operator, :address), # 经办人地址，输入身份证上的地址
          operatoreidvalidbegin: m.dig(:operator, :preriod).to_a[0]&.gsub('-', ''), # 经办人身份证有效期开始
          operatoreidvalid: m.dig(:operator, :preriod).to_a[1]&.gsub('-', ''), # 经办人身份证有效期
          operatoreidfrontphoto: get_zt_img(m, 'operator.idcard_front_img'), # 经办人身份证正面照
          operatoreidbackphoto: get_zt_img(m, 'operator.idcard_back_img'), # 经办人身份证背面照
          legalname: m.dig(:owner, :name), # 法人姓名
          legalidtype: (m.dig(:owner, :idcard_type).present? ? m.dig(:owner, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:owner, :idcard_type).to_s) : nil), # 法人证件类型
          legalid: m.dig(:owner, :idcard_num), # 法人身份证号
          legaladdr: m.dig(:owner, :address), # 法定代表人地址，输入身份证上的地址
          legalidvalidbegin: m.dig(:owner, :preriod).to_a[0]&.gsub('-', ''), # 法人身份证有效期开始
          legalidvalid: m.dig(:owner, :preriod).to_a[1]&.gsub('-', ''), # 法人身份证有效期
          legalidfrontphoto: get_zt_img(m, 'owner.idcard_front_img'), # 法人身份证正面照
          legalidbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 法人身份证背面照
          controllerinfos: controllerinfos.present? ? [controllerinfos] : nil,
          # controlleridphotozip: get_zt_img(m, 'controller.idcard_img_zip'), # 实际控制人/受益所有人 证件影像压缩文件
          # controlleridphotozip: zip_key, # 实际控制人/受益所有人 证件影像压缩文件
          # franchisedlicencephotozip: get_zt_img(m, 'controller.license_img_zip'), # 专营资质证件影像压缩文件
          storephoto: get_zt_img(m, 'business.store_img'), # 门头照
          storeinsidephoto: get_zt_img(m, 'business.storeinside_img'), # 内部经营照
          holdingbusinesslicensephoto: get_zt_img(m, 'owner.handheld_license_img'), # 法定代表人/经办人于经营场所手持营业执照照片
        }.compact_blank
        # 如果有传zip直接取，没有则帮忙压缩，再取
        if m.dig(:controller, :idcard_img_zip).present?
          body[:merinfos][:controlleridphotozip] = get_zt_img(m, 'controller.idcard_img_zip')
        else
          zip_key = zip_to_zt(merchant)
          body[:merinfos][:controlleridphotozip] = zip_key
        end
      elsif merchant[:license_type] == 2
        # 个体工商户
        body[:merinfos] = {
          # businesslicenseno: m.dig(:corporate, :license_num), # 营业执照编号 不允许修改
          businesslicensevalidbegin: m.dig(:corporate, :preriod).to_a[0]&.gsub('-', ''), # 营业执照有效期开始
          businesslicensevalid: m.dig(:corporate, :preriod).to_a[1]&.gsub('-', ''), # 营业执照有效期
          businesslicensephoto: get_zt_img(m, 'corporate.license_img'), # 营业执照照片
          managername: m.dig(:owner, :name), # 经营者姓名
          # managercertype: m.dig(:idcard_type), # 经营者证件类型
          managercertype: (m.dig(:owner, :idcard_type).present? ? m.dig(:owner, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:owner, :idcard_type).to_s) : nil), # 经营者证件类型
          managerid: m.dig(:owner, :idcard_num), # 经营者身份证号
          manageraddr: m.dig(:owner, :address), # 经营者地址，输入身份证上的地址
          manageridvalidbegin: m.dig(:owner, :preriod).to_a[0]&.gsub('-', ''), # 经营者身份证有效期开始
          manageridvalid: m.dig(:owner, :preriod).to_a[1]&.gsub('-', ''), # 经营者身份证有效期
          manageridphoto: get_zt_img(m, 'owner.idcard_front_img'), # 经营者身份证正面照
          manageridbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 经营者身份证背面照
          managerhandleidphoto: get_zt_img(m, 'owner.handheld_idcard_img'), # 经营者手持身份证照片
          storephoto: get_zt_img(m, 'business.store_img'), # 店铺门牌照片
          cashierdeskphoto: get_zt_img(m, 'business.cashierdesk_img'), # 收银台照片
          storeinsidephoto: get_zt_img(m, 'business.storeinside_img'), # 店铺内照片
          proofphoto: get_zt_img(m, 'business.proof_img'), # 租赁协议/产权证明/集中经营场所证明照
        }.compact_blank
      else
        # 小微商户
        body[:merinfos] = {
          # responsiblecertype: m.dig(:owner, :idcard_type), # 负责人证件类型
          responsiblecertype: (m.dig(:owner, :idcard_type).present? ? m.dig(:owner, :idcard_type).to_s == '99' ? '99' : ('0' + m.dig(:owner, :idcard_type).to_s) : nil), # 负责人证件类型
          # responsibleid: m.dig(:owner, :idcard_num), # 负责人身份证号 不允许修改
          responsibleidaddr: m.dig(:owner, :address), # 负责人地址，输入身份证上的地址
          responsibleidbegin: m.dig(:owner, :preriod).to_a[0]&.gsub('-', ''), # 负责人身份证有效期开始
          responsibleidvalid: m.dig(:owner, :preriod).to_a[1]&.gsub('-', ''), # 负责人身份证有效期
          responsibleidfrontphoto: get_zt_img(m, 'owner.idcard_front_img'), # 负责人身份证正面照
          responsibleidbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 负责人身份证背面照
          storephoto: get_zt_img(m, 'business.store_img'), # 店铺门牌照片
          storeinsidephoto: get_zt_img(m, 'business.storeinside_img'), # 店铺内照片
        }.compact_blank
      end
      d = { body: body, head: head }
      puts d.to_json
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, merchant) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, merchant)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000' && ret[:message][:data][:body][:phonetoken].present?
        merchant.partial_update("zt_info.phonetoken" => ret[:message][:data][:body][:phonetoken])
      end
      if ret[:message][:data][:head][:respcode] == 'C000000000' && ret[:message][:data][:body][:modifystate] != '2'
        if ret[:message][:data][:body][:modifystate] == '4'
          Debug.log(title: 'ztfz_change_merinfo_state_4', tranflow: tranflow, param: m)
        else
          Debug.log(title: 'ztfz_change_merinfo', request: d, ret: ret)
        end
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        data: ret[:message][:data][:body].merge({ tranflow: tranflow })
      }
    end

    # 基本信息修改
    def change_basicinfo merchant, m
      pm = merchant.tenant_merchant? ? merchant.platform_merchant : merchant
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      # url = 'https://test2.umbpay.com.cn/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS024',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      if m[:business].present?
        address_com = {
          provinceCode: m[:business][:area_code].to_s[0, 2] + '0000',
          cityCode: m[:business][:area_code].to_s[0, 4] + '00',
          districtCode: m[:business][:area_code].to_s[0, 6],
          address: m[:business][:address].to_s,
        }
      else
        address_com = nil
      end
      body = {
        merid: merchant.dig(:zt_info, :merid), # 二级商户号
        severurl: MyEnv.https_prefix + '/web/notifies/zt_sign_basicinfo_cb', # 服务器通知地址。接口有问题，要求必填，那就传一个
        # serverurl: MyEnv.https_prefix + '/web/notifies/zt_sign_basicinfo_cb', # 服务器通知地址
        corname: (m[:license_type] == 3 ? m.dig(:owner, :name) : m.dig(:corporate, :full_name)), # 商户名称
        shortname: m.dig(:business, :short_name), # 商户简称
        registeraddress: address_com, # 注册地址
        managementaddress: address_com, # 经营地址
        phone: m.dig(:owner, :mobile), # 联系人手机 个体工商户和小微必输
        email: m.dig(:owner, :email), # 联系人邮箱 小微必输
      }.compact_blank
      if body[:corname].present?
        if merchant[:license_type] == 1 || merchant[:license_type] == 2
          # 企业 || 个体工商户
          body[:supplyinfos] = {
            businesslicensevalidbegin: m.dig(:corporate, :preriod).to_a[0]&.gsub('-', ''), # 营业执照有效期开始
            businesslicensevalid: m.dig(:corporate, :preriod).to_a[1]&.gsub('-', ''), # 营业执照有效期
            businesslicensephoto: get_zt_img(m, 'corporate.license_img'), # 营业执照照片
            busaprvrenamephoto: get_zt_img(m, 'corporate.change_info_img'), # 工商核准更名通知书扫描件
          }.compact_blank
        else
          # 小微商户
          body[:supplyinfos] = {
            responsibleidfrontphoto: get_zt_img(m, 'owner.idcard_front_img'), # 负责人身份证正面照
            responsibleidbackphoto: get_zt_img(m, 'owner.idcard_back_img'), # 负责人身份证背面照
          }.compact_blank
        end
      end
      d = { body: body.compact_blank, head: head }
      puts d.to_json
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, merchant) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, merchant)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000' && ret[:message][:data][:body][:modifystate] != '2'
        Debug.log(title: 'ztfz_change_basicinfo', request: d, ret: ret)
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        data: ret[:message][:data][:body]
      }
    end

    # 信息回填验证
    def change_verify m, param
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      # url = 'https://test2.umbpay.com.cn/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS025',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: m.dig(:zt_info, :merid), # 二级商户号
        tranamt: param[:tranamt],
        phonevercode: param[:phonevercode],
        phonetoken: m.dig(:zt_info, :phonetoken),
      }.compact_blank
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = ztfz_decrypt(response.body, m)
      # log.update(response: resp)
      ret = JSON.parse(resp).deep_symbolize_keys
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000' && ret[:message][:data][:body][:modifystate] != '2'
        Debug.log(title: 'ztfz_change_verify', request: d, ret: ret)
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
        data: ret[:message][:data][:body]
      }
    end

    # 中投代付绑卡，只需要返回加密后的数据即可
    def ztfzdf_bind zb
      m = zb.merchant
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      # url = 'http://test.umbpay.com.cn:12080/cmsmeraccess/trans/service.do'
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      tranflow = (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6)
      zb.update!(tranflow: tranflow)
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: tranflow,
        trancode: 'CAS023',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S'),
        ztpage: true
      }
      bcs = zb.bank_cards.map do |bc|
        if bc[:account_type] == 0
          {
            accountNo: bc[:account_num],
            accountName: bc[:owner_name],
            bankCode: bc[:zt_bank_code],
            bankCardCstType: '00',
            certType: '01',
            certNo: bc[:idcard_num],
          }
        else
          {
            accountNo: bc[:account_num],
            accountName: bc[:owner_name],
            bankCode: bc[:zt_bank_code],
            bankCardCstType: '01',
          }
        end
      end
      pr = PayRoute.enabled.where({ merchant_id: zb.merchant_id }).first
      merid = ''
      if pr.present?
        merid = pr[:channel_mch_id]
      else
        pr = PayRoute.enabled.where({ merchant_id: zb.merchant[:platform_merchant_id] }).first
        merid = pr[:channel_mch_id] if pr.present?
      end
      body = {
        merid: merid, # 二级商户号
        serverurl: MyEnv.https_prefix + '/web/notifies/ztfzdf_bind_cb', # 服务器通知地址
        weburl: zb[:weburl], # weburl, # 前端返回地址
        whilelist: bcs, # 白名单
      }

      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ztfz_sign(d, m) } }
      ztfz_encrypt(data)
      # {
      #   formatType: 'json',
      #   cryptType: 'cert',
      #   signType: 'cert',
      #   data: ztfz_encrypt(data)
      # }
    end

  end
end
