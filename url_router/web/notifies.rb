# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns

  WEB_NOTIFY_PATH = {
    qiniu:          '/web/notifies/qiniu',
    single_qiniu:   '/web/notifies/single_qiniu',
  }

  class Url_Web_Notifies < AppBase

    # 0.代表 merchants 下的 business 的 images
    # 1.代表 merchants 下的 corporate 的 images
    # 2.代表 merchants 下的 owner 的 images

    Fields = {
        '0' => 'business.images',
        '1' => 'corporate.images',
        '2' => 'owner.images'
    }
    post '/qiniu' do
      QiniuNotify.create(@t) # rescue Debug.log_ex($!, title: 'qiniu noitfy ex')
      halt_err :qiniu_notify_verify_fail unless Qiniu.notify_verify_ok?(self)

      if @t[:img_type] == '4'
        # 这里是配置限制付款人的图片资料，不更新配置，由前端上传返回的key
        # 一些不需要后端更新，前端上传key的都使用此种
        halt_ok data: @t.slice(:key, :mime_type) # 此消息会经由七牛，返回给前端。
      elsif @t[:img_type] == '3' # 商户配置中的logo
        Merchant.find(@t[:merchant_id]).merchant_config.update(logo: @t[:key])
      elsif k = Fields[@t[:img_type]]
        Merchant.where(id: @t[:merchant_id]).add_to_set k => @t[:key]
      else
        BankCard.where(merchant_id: @t[:merchant_id], id: @t[:bank_card_id]).add_to_set 'images' => @t[:key]
      end
      halt_ok data: @t.slice(:key, :mime_type) # 此消息会经由七牛，返回给前端。
    end

    # 简单版本获取token后，只返回七牛的key
    apost '/single_qiniu' do
      qn = QiniuNotify.create(@t)
      halt_err :qiniu_notify_verify_fail unless Qiniu.notify_verify_ok?(self)

      # 中投上传图片
      if @t[:zt] == '1' && SysConfig.first[:upload_out_service].blank?
        # t1 = Time.current.to_f
        # puts 'upload_zt_time_log'
        # puts t1
        # r = ZtSignUtils.upload(@t[:key])
        # t2 = Time.current.to_f
        # puts t2
        # puts t2 - t1
        # halt_err msg: r[:key] unless r[:ret]
        # qn.update(zt_key: r[:key])

        # file = MyEnv.config[:qiniu_url] + '/' + @t[:key]
        # file_size = Net::HTTP.get_response(URI.parse(file)).to_hash['content-length'][0].to_i
        file_metadata = Qiniu.fetch_metadata(@t[:key])
        if file_metadata[:error]
          halt_err msg: file_metadata[:error]
        elsif (file_metadata[:fsize] / 1024).to_i > 500
          halt_err msg: '文件太大，不能超过500KB'
        else
          doc = ZtSignUtils.upload(@t[:key], Merchant.where(_id: @t[:merchant_id]).first)
          url = 'https://www.umbpay.cn/cmsmeraccess/public/imageUpload.do' # 生产环境
          AsyncHttp.form_post(url, body: doc).notify(self)
          callback do |http|
            r = Json(ZtSignUtils.ztfz_decrypt(http.response, Merchant.where(_id: @t[:merchant_id]).first))
            ret = Json(r[:data])
            if ret[:respCode] == 'C000000000'
              qn.update(zt_key: ret[:pictureid])
              halt_ok data: @t.slice(:key, :mime_type) # 此消息会经由七牛，返回给前端。
            else
              halt_err msg: ret[:respMsg]
            end
          rescue
            Debug.log(title: 'zt_upload_err', debug_doc: ex_debug_info($!))
            halt_err msg: 'zt_upload_err'
          end

          errback do |debug_doc|
            Debug.log(title: 'zt_upload_net_err', debug_doc: debug_doc)
            halt_err msg: 'zt_upload_net_err'
          end
        end
      elsif @t[:snb] == '1'
        file = MyEnv.config[:qiniu_url] + '/' + @t[:key]
        sftp_file = '/home/sftpuser1' + '/snb_images/images/' + @t[:key]
        open(sftp_file, 'wb'){ |f| f << open(file).read }
        halt_ok data: @t.slice(:key, :mime_type) # 此消息会经由七牛，返回给前端。
      elsif @t[:wqf] == '1'
        file_metadata = Qiniu.fetch_metadata(@t[:key])
        if file_metadata[:error]
          halt_err msg: file_metadata[:error]
        elsif (file_metadata[:fsize] / 1024).to_i > 500
          halt_err msg: '文件太大，不能超过500KB'
        else
          # 上传到微企付
          r = WqfUtils.upload(qn)
          if r[:ret]
            halt_ok data: @t.slice(:key, :mime_type) # 此消息会经由七牛，返回给前端。
          else
            halt_err msg: r[:msg]
          end
        end
      else
        halt_ok data: @t.slice(:key, :mime_type) # 此消息会经由七牛，返回给前端。
      end
    end

    # 微企付开通成功回调
    post '/wqf_open_cb' do
      puts '微企付开通成功回调'
      puts @t
      r = @t[:event_content]
      if r[:status] == 'FINISH' && r[:product_details][0][:status] == 'SUCCESS'
        m = Merchant.find_by('wqf_info.request_no' => r[:request_no])
        if m.present?
          bc = BankCard.find(m.dig(:wqf_info, :bank_card_id))
          m.partial_update wqf_info: {
            ent_id: r[:ent_id],
            ent_acct_id: r[:product_details][0][:accounts][0][:ent_acct_id],
            ent_name: m.dig(:corporate, :full_name),
            bank_account_number_last4: bc[:account_num][-4, 4],
          }
        end
      end
      resp = { retcode: 0, retmsg: 'OK' }
      content_type :json
      halt resp.to_json
    end

    # 中投进件成功后的回调
    post '/zt_sign_one_cb' do
      ret = nil
      MerchantConfig.where(zt_platmerid: { '$ne' => nil }).each do |mc|
        ret = Json(ZtSignUtils.ztfz_decrypt(@t[:data], mc.merchant)) rescue nil
        break unless ret.nil?
      end
      ret = Json(ZtSignUtils.ztfz_decrypt(@t[:data])) if ret.nil?
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        m = Merchant.find_by('zt_info.merid' => ret[:message][:data][:body][:merid])
        m.partial_update(
          'zt_info.one_status' => ret[:message][:data][:body][:status],
        )
        if m.platform_merchant.merchant_config[:zt_sign_one_notify_url].present?
          udoc = m.as_json + { zt_sign_one_status: ret[:message][:data][:body][:status] }
          t = {
            url:             m.platform_merchant.merchant_config[:zt_sign_one_notify_url],
            jwt_str:         udoc.to_pooul_jwt,
            merchant_id:     m.id,
            jwt_content:     udoc
          }
          k = 'zt_sign_one_status'
          NotifyJob.Constget(k).push!(t)
        end
      else
        Debug.log(title: 'zt_sign_one_cb_respcode_not_0', ret: ret)
      end
      halt 'SUCC'
    end

    # {
    #   "message": {
    #     "data": {
    #       "head": {
    #         "mertrandate": "20200229",
    #         "mertrantime": "004055",
    #         "platmerid": "CF2000733932",
    #         "respcode": "C000000000",
    #         "respmsg": "签约成功",
    #         "trancode": "CMS014",
    #         "tranflow": "CF200073393220200229460f00cb15c9",
    #         "ztpage": "true"
    #       },
    #       "body": {
    #         "cerFeeChargeMode": "",
    #         "merid": "CM2001911282",
    #         "merratelist": "",
    #         "phonetoken": "ME20200229004026585865",
    #         "serverurl": "https://api-dev.pooul.com/web/notifies/zt_sign_cb",
    #         "weburl": ""
    #       }
    #     },
    #     "sign": "FVnEvZ6kSYpglJPvryk4QLdplt98MOyJVRruxo1orbsxNKgRinbeB7adeB3iW4o9W92Cx5xLKXu9kvNGT2b+jqIYs0Jkpf67QC4vv9SmXco5VRv/t915mcko8pYu8VSZCHci8iBzelq4L0hiMrE5CYQC+4pgo4b7Uc0FYmSML/4w9GsZvWXFIiIYh7zAEZvNM8Ace+TrPoxzaYw3Tuw9HDti5X9ztyAw5ji68O1NXeFgi2ER1J7a5ewZS/PNwM5rDeoh0yYYQuUhicMLWeK/9W7nvM0mdqkA6XhuhgqKeziWuuL7+oAQy36T8Zbd4dM6Q9jQIPv5l+Q9WnlFDciL/g=="
    #   }
    # }
    # 中投签约成功后的回调
    post '/zt_sign_cb' do
      ret = nil
      MerchantConfig.where(zt_platmerid: { '$ne' => nil }).each do |mc|
        ret = Json(ZtSignUtils.ztfz_decrypt(@t[:data], mc.merchant)) rescue nil
        break unless ret.nil?
      end
      ret = Json(ZtSignUtils.ztfz_decrypt(@t[:data])) if ret.nil?
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        m = Merchant.find_by('zt_info.merid' => ret[:message][:data][:body][:merid])
        m.partial_update(
          'zt_info.zt_sign_three' => true,
          'zt_info.verify_bank_card_id' => m.dig(:zt_info, :bind_bank_card_id)
        )
        if m.dig(:zt_info, :notify_url).present?
          m.reload
          udoc = m.as_json + { bank_card_info: BankCard.find(m.dig(:zt_info, :bind_bank_card_id)).as_json }
          t = {
            url:             m.dig(:zt_info, :notify_url),
            jwt_str:         udoc.to_pooul_jwt,
            merchant_id:     m.id,
            jwt_content:     udoc
          }
          k = 'zt_sign_three_cb'
          NotifyJob.Constget(k).push!(t)
        end
      else
        Debug.log(title: 'zt_sign_cb_respcode_not_0', ret: ret)
      end
      halt 'SUCC'
    end

    # 中投分账代付绑卡成功后的回调
    post '/ztfzdf_bind_cb' do
      ret = nil
      MerchantConfig.where(zt_platmerid: { '$ne' => nil }).each do |mc|
        ret = Json(ZtSignUtils.ztfz_decrypt(@t[:data], mc.merchant)) rescue nil
        break unless ret.nil?
      end
      ret = Json(ZtSignUtils.ztfz_decrypt(@t[:data])) if ret.nil?
      zb = ZtfzdfBind.where(tranflow: ret[:message][:data][:head][:tranflow]).first
      if zb.present?
        bcs = []
        zb[:bank_cards].each do |bc|
          bc = BankCard.find(bc[:_id])
          bc.update!(ztfzdf_bind: true)
          bcs << bc.as_json
        end
        if zb[:notify_url].present?
          udoc = { bank_cards: bcs }
          t = {
            url:             zb[:notify_url],
            jwt_str:         udoc.to_pooul_jwt,
            jwt_content:     udoc
          }
          k = 'ztfzdf_bind_cb'
          NotifyJob.Constget(k).push!(t)
        end
      else
        Debug.log(title: 'ztfzdf_bind_cb_zb_not_exist', ret: ret)
      end
      halt 'SUCC'
    end

    # {
    #   "account_num":"6226220310006373",
    #   "contractId": "xxx",
    #   "contractAmt": "xxx",
    #   "contractStatus":"2",
    #   "tradeno":"5d561ffb01c9113a7136907b",
    #   "name":"王立健",
    #   "mobile":"13631438469",
    #   "bank_name":"民生银行",
    #   "apply_id":"BA2019081613380596762578944"
    # }
    # 江山金服，授信成功，有回调
    apost '/jsjf' do
      @t = Json(@t) if @t === String
      Debug.log(title: 'jsjf_apply_notify', body: @t)
      puts @t[:contractAmt]&.to_cent
      apply = LoanApply::Jsjf.where(id: @t[:tradeno]).first
      if apply.blank?
        Debug.log(title: 'jsjf_notity_fail', memo: 'tradeno_empty', body: @t)
        halt 'tradeno_empty'
      else
        apply.update!({
          out_apply_id: @t[:apply_id],
          repay_account_num: @t[:account_num],
          repay_bank_name: @t[:bank_name],
          repay_owner_name: @t[:name],
          contract_id: @t[:contractId],
          contract_fee: @t[:contractAmt]&.to_cent,
          status: (@t[:contractStatus] == '0' ? 1 : (@t[:contractStatus] == '1' ? 2 : 3)),
        }.compact)
        halt 'success'
      end
    end

    # 广州结算中心代扣，签约成功的回调
    post '/gzjszx_apply' do
      @t = Json(@t) if @t === String
      Debug.log(title: 'gzjszx_apply_notify', body: @t)
      bc = BankCard.where(gzjszx_apply_no: @t[:transactionNum]).first
      if bc.blank?
        Debug.log(title: 'gzjszx_apply_fail', memo: 'apply_no_empty', body: @t)
      else
        if @t[:errorType] == 'I1'
          bc.update!({ gzjszx_apply: true, gzjszx_apply_at: Time.current })
        else
          bc.update!({ gzjszx_apply: false, gzjszx_apply_msg: @t[:errorMsg] })
        end
        m = bc.merchant
        mc = MerchantConfig.where(merchant_id: bc.merchant[:platform_merchant_id]).first
        if mc.present? && mc[:gzjszx_notify_url].present?
          udoc = bc.as_json
          t = {
            url:             mc[:gzjszx_notify_url],
            jwt_str:         udoc.to_pooul_jwt,
            merchant_id:     m.id,
            jwt_content:     udoc
          }
          k = 'gzjszx_apply_cb'
          NotifyJob.Constget(k).push!(t)
        end
      end
      halt 'success'
    end

    # 分销易对账文件接收成功通知
    post '/cmbc_file' do
      s = CmbcNotify.create! @t
      Debug.log(title: 'test_cmbc_file_log', body: @t)
      begin
        s.write_to_cmbc_file
        resp = @t.slice(:reqSeq, :merchantNum) + {
          transCode: '73402FTNC',
          reqSeq: '',
          respTime: Time.current.strftime('%H%M%S%L'),
          respStatus: 'S',
          respCode: '0',
          respDesc: 'SUCCESS'
        }
      rescue Exception => e
        Debug.log_ex($!, title: 'cmbc_write_to_cmbc_file_ex')
        resp = @t.slice(:reqSeq, :merchantNum) + {
          transCode: '73402FTNC',
          reqSeq: '',
          respTime: Time.current.strftime('%H%M%S%L'),
          respStatus: 'E',
          respCode: '0',
          respDesc: 'ERROR'
        }
      end

      content_type :json
      halt resp.to_json
    end

    # {
    #   transCode: SCS_N000001, 余额通知的交易码
    #   reqSeq : 民生请求我们时候发送过来的
    #   respSeq : 空字符串
    #   merchantNum : 民生给的分销易的商户号, 请求我们的时候有发
    #   respTime : 响应时间，HHmmssSSS
    #   respStatus : 响应结果状态（S : 成功，E : 失败，R : 未知，P : 执行中）
    #   respCode : 错误码 有错误时返回，错误按照我们这边的标准
    #   respDesc : 错误信息 有错误时返回
    # }
    post '/cmbc' do
      s = CmbcNotify.create! @t
      begin
        s.write_to_cmbc_fund
        resp = @t.slice(:reqSeq, :merchantNum) + {
          transCode: 'SCS_N000001',
          respSeq: '',
          respTime: Time.current.strftime('%H%M%S%L'),
          respStatus: 'S',
          respCode: '0',
          respDesc: 'SUCCESS'
        }
      rescue Exception => e
        Debug.log_ex($!, title: 'cmbc_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: #{ MyEnv.config[:stage] }，转账通知接收失败",
          :body    => "转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        resp = @t.slice(:reqSeq, :merchantNum) + {
          transCode: '73402FTNC',
          reqSeq: '',
          respTime: Time.current.strftime('%H%M%S%L'),
          respStatus: 'E',
          respCode: '0',
          respDesc: 'ERROR'
        }
      end

      content_type :json
      halt resp.to_json
    end

    # 直销账簿来的通知
    post '/zxzb' do
      puts '通知请求报文'
      puts @t
      s = CmbcNotify.create! @t
      begin
        s.zxzb_write_to_cmbc_fund
        resp = @t.slice(:reqSeq, :merchantNum) + {
          transCode: 'EIST_N01000401',
          respSeq: '',
          respTime: Time.current.strftime('%H%M%S%L'),
          respStatus: 'S',
          respCode: '0',
          respDesc: 'SUCCESS'
        }
        puts '通知返回报文'
        puts resp
      rescue Exception => e
        Debug.log_ex($!, title: 'zxzb_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: zxzb_#{ MyEnv.config[:stage] }，直销账簿转账通知接收失败",
          :body    => "直销账簿转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        resp = @t.slice(:reqSeq, :merchantNum) + {
          transCode: 'EIST_N01000401',
          reqSeq: '',
          respTime: Time.current.strftime('%H%M%S%L'),
          respStatus: 'E',
          respCode: '0',
          respDesc: 'ERROR'
        }
      end

      content_type :json
      halt resp.to_json
    end

    # 应该是要用mid来接通知
    post '/ddsyt/:mid' do |mid|
    # post '/ddsyt' do
      if MyEnv.config[:stage] == 'development'
        mid = '8420747197020163'
      end
      puts '订单收银台通知请求报文'
      puts @t
      s = CmbcNotify.create! @t.merge(merchant_id: mid)
      begin
        s.ddsyt_write_to_cmbc_fund
        halt 'SUCCESS'
      rescue Exception => e
        Debug.log_ex($!, title: 'ddsyt_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: ddsyt_#{ MyEnv.config[:stage] }，订单收银台转账通知接收失败",
          :body    => "订单收银台转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        halt 'ERROR'
      end
    end

    # 收款通
    post '/skt' do
      puts '收款通通知请求报文'
      puts @t
      s = CmbcNotify.create! @t
      begin
        s.skt_write_to_cmbc_fund
        resp = @t.slice(:reqSeq, :merchantNum) + {
          respStatus: 'S',
          respTime: Time.current.strftime('%H%M%S%L'),
          transCode: '902010008',
          body: '',
          respDate: Time.current.strftime('%Y%m%d'),
        }
      rescue Exception => e
        Debug.log_ex($!, title: 'skt_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: skt_#{ MyEnv.config[:stage] }，收款通转账通知接收失败",
          :body    => "收款通转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        resp = @t.slice(:reqSeq, :merchantNum) + {
          respStatus: 'E',
          respTime: Time.current.strftime('%H%M%S%L'),
          transCode: '902010008',
          body: '',
          respDate: Time.current.strftime('%Y%m%d'),
        }
      end
      content_type :json
      halt resp.to_json
    end

    # 苏宁小额打款通知
    post '/snb/pay_verify' do
      puts '苏宁小额打款通知，通知报文'
      puts @t
      # 找到有苏宁配置的
      pm = PlatformMerchant.where(snb_config: { '$ne' => nil }).first
      s = CmbcNotify.create! @t.merge(merchant_id: pm.id)
      begin
        s.snb_pay_verify_update_mch
        # 响应，需要给个签名
        resp =  { respCode: '00000000' }
        resp[:signature] = SnbUtils.sign(resp, pm)
        content_type :json
        halt resp.to_json
      rescue Exception => e
        Debug.log_ex($!, title: 'snb_fund_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: snb_fund_#{ MyEnv.config[:stage] }，苏宁转账通知接收失败",
          :body    => "苏宁转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        halt 'ERROR'
      end
    end

    # 苏宁入金通知
    post '/snb/fund' do
      puts '苏宁入金通知，通知报文'
      puts @t
      # 找到有苏宁配置的
      pm = PlatformMerchant.where(snb_config: { '$ne' => nil }).first
      s = CmbcNotify.create! @t.merge(merchant_id: pm.id)
      begin
        s.snb_fund_write_to_cmbc_fund
        # 响应，需要给个签名
        resp =  { respCode: '00000000' }
        resp[:signature] = SnbUtils.sign(resp, pm)
        content_type :json
        halt resp.to_json
      rescue Exception => e
        Debug.log_ex($!, title: 'snb_fund_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: snb_fund_#{ MyEnv.config[:stage] }，苏宁转账通知接收失败",
          :body    => "苏宁转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        halt 'ERROR'
      end
    end

    # 苏宁对账单生成通知
    post '/snb/bill' do
      puts '苏宁对账文件生成通知，通知报文'
      puts @t
      # 响应，需要给个签名
      resp =  {
        respCode: '00000000',
        signature: '6a05c214bd3137e3c9af47045ca5ac7ffdcd54559b8f6bac9d94d804e9dde64f48c92b172aa0ab1b56e17e01d7ad2f5a98084172a45fbe1a967177f008df646c76fd92e79863ea5796708507a63813c004c02990497110d8966910c4785f45196db682631a400da101474617a9c18d7dc2bb1d57c4d4394697136e4b81b4eb73118db4cb97c8e07f3c86cebde70214b908cf12378b4bf895db788bb85fa25dfb3713291108761fa6bf66e5041c580735ff453133cf8d8278008089e24641a49db98a3c373984aa9fcce45735122dc8957fe487deca46757db1391a61b9b4040551f3525b6ecec34ecdbfd17dd0c97d1ba0efe793ab65cfa620adeed4ee187a66'
      }
      content_type :json
      halt resp.to_json
    end

    # 苏宁生态资金入金通知
    post '/snb_stzj/fund' do
      puts '苏宁生态资金入金通知，通知报文'
      puts @t
      s = CmbcNotify.create! @t
      begin
        s.stzj_fund_write_to_cmbc_fund
        # 响应，需要给个签名
        resp =  { respCode: '00000000' }
        resp[:signature] = StzjUtils.sign(resp)
        content_type :json
        halt resp.to_json
      rescue Exception => e
        Debug.log_ex($!, title: 'stzj_fund_write_to_cmbc_fund_ex')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn',
          :subject => "严重：环境: snb_fund_#{ MyEnv.config[:stage] }，苏宁生态资金转账通知接收失败",
          :body    => "苏宁生态资金转账通知接收失败，报错: #{ e.message }\r\n" + e.backtrace.to_a.reverse.join("\r\n"),
        )
        halt 'ERROR'
      end
    end

    # 苏宁生态资金对账单生成通知
    post '/snb_stzj/bill' do
      puts '苏宁生态资金对账文件生成通知，通知报文'
      puts @t
      # 响应，需要给个签名
      resp =  {
        respCode: '00000000',
        signature: '3d5e2ad61515b2daee11561be1dc838670a4787951123730cad6664002c6bb99ddfa4bf9e9745e3037bfe269c5efb5954f5c2ba58810fdf581756818ef37286d915def848e4d2d2be67cd5b707ac43f866f583fcf9394ac34e2b9d9c0240034df39a74c566de28fb0f873dcaa73dfdded6d9c140bba4993157560c5ce13e05e19555419cff4905c1d67e5d95997d9ffa92c6ff1664c1f25352213929069bebea89ec2082674cd37748226563248f0b9139e7b1a4c98de0a7a42f3b44dd7108ad090a1807abc13e075b3ce0c62fde772ad49984e71adb372c78ece649d6f3b7cbdb57cdc958baf17202422eb3e094e1b12711af2fd457651301cb8fc92568b016'
      }
      content_type :json
      halt resp.to_json
    end

    # 苏宁生态资金清算对账单生成通知
    post '/snb_stzj/settle_bill' do
      puts '苏宁生态资金清算对账文件生成通知，通知报文'
      puts @t
      # 响应，需要给个签名
      resp =  {
        respCode: '00000000',
        signature: '3d5e2ad61515b2daee11561be1dc838670a4787951123730cad6664002c6bb99ddfa4bf9e9745e3037bfe269c5efb5954f5c2ba58810fdf581756818ef37286d915def848e4d2d2be67cd5b707ac43f866f583fcf9394ac34e2b9d9c0240034df39a74c566de28fb0f873dcaa73dfdded6d9c140bba4993157560c5ce13e05e19555419cff4905c1d67e5d95997d9ffa92c6ff1664c1f25352213929069bebea89ec2082674cd37748226563248f0b9139e7b1a4c98de0a7a42f3b44dd7108ad090a1807abc13e075b3ce0c62fde772ad49984e71adb372c78ece649d6f3b7cbdb57cdc958baf17202422eb3e094e1b12711af2fd457651301cb8fc92568b016'
      }
      content_type :json
      halt resp.to_json
    end

    # post '/cmbc_notify_debug' do
    #   s = CmbcNotify.find(params[:id])
    #   begin
    #     s.write_to_cmbc_fund
    #     resp = @t.slice(:reqSeq, :merchantNum) + {
    #       transCode: 'SCS_N000001',
    #       respSeq: '',
    #       respTime: Time.current.strftime('%H%M%S%L'),
    #       respStatus: 'S',
    #       respCode: '0',
    #       respDesc: 'SUCCESS'
    #     }
    #   rescue Exception => e
    #     Debug.log_ex($!, title: 'cmbc_notify_debug_write_to_cmbc_fund_ex')
    #     resp = {}
    #   end

    #   content_type :json
    #   halt resp.to_json
    # end

    # 接收中台发送的通知，更新cmbc.fund记录（并记账，发通知给平台商户）
    # {
    #     "svrId": "56500201809070005478333", #流水号
    #     "acntNo": "607065225", #收款方账号
    #     "acntName": null, #收款方户名，我查了一些都是为空
    #     "type": "2", #收支类型，1.支出，2收入，这种业务只有2的
    #     "amount": "109189.00", #收支金额
    #     "opAcntNo": "6236682940001459201",  #付款人账号
    #     "opAcntName": "雷柏宝",  #付款人户名
    #     "opBankName": null, #付款银行名称
    #     "explain": ":001053收款", #付款备注信息，包含了入到哪一个子商户的
    #     "virtual_num": #中台把民生的虚账户直接写在这里，从 explain 中取六位再再前面加上帝王的账号
    #     "tran_at": #中台把民生那边 actDate + timestamp变成时间戳
    # }
    # DICTS
    # svrId	reqSeq	流水号
    # virtual_num	payeeAccNo	收款方账号
    # acntName	payeeAccName	收款方户名，我查了一些都是为空
    # type	dcFlag	收支类型，1.支出，2收入，这种业务只有2的
    # amount	tran_amount_fee	收支金额
    # opAcntNo	draweeAccNo	付款人账号
    # opAcntName	draweeAccName	付款人户名
    # opBankName	draweePartyName	付款银行名称
    # explain	summary	付款备注信息，包含了入到哪一个子商户的
    # virtual_num	fundAcc	中台把民生的虚账户直接写在这里，从 explain 中取六位再再前面加上帝王的账号
    # tran_at	tran_at	中台把民生那边 actDate + timestamp变成时间戳
    # 通过 virtual_num找到 merchant_id	merchant_id	入驻商户编号
    Dicts = {
      svrId: 'reqSeq',
      virtual_num: 'payeeAccNo',
      acntName: 'payeeAccName',
      type: 'dcFlag',
      amount: 'tran_amount_fee',
      opAcntNo: 'draweeAccNo',
      opAcntName: 'draweeAccName',
      opBankName:	'draweePartyName',
      explain: 'postscript',
      # virtual_num: 'fundAcc',
    }
    post '/yq_cmbc' do
      t = @t.rename_keys(Dicts)
      t[:fundAcc] = t[:payeeAccNo]
      t[:merchant_id] = Merchant.find_by('cmbc_yq.virtual_num' => t[:payeeAccNo]).id rescue halt('no_such_merchant')

      CmbcFund.create! t
      halt 'success'
    end

  end
end
