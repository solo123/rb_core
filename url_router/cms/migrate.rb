module Ns
  class Url_Cms_Migrate < AppBase

    get '/clear_merchants' do
      Merchant.where(platform_merchant_id: params[:merchant_id]).update_all(cmbc_yq: {})
      halt_ok
    end

    # 制作整月新汇总
    get '/make_summary' do
      pooul_superuser_only!
      pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" w_date=' + params[:w_date].to_s + ' ruby make_new_summary.rb')
      Process.detach(pid)
      halt_ok
    end

    # 删除整月新汇总
    get '/delete_summary' do
      pooul_superuser_only!
      pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" act=delete w_date=' + params[:w_date].to_s + ' ruby make_new_summary.rb')
      Process.detach(pid)
      halt_ok
    end

    # 制作整月商户数据汇总
    get '/make_merchant_summary' do
      pooul_superuser_only!
      pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" w_date=' + params[:w_date].to_s + ' ruby make_merchant_summary.rb')
      Process.detach(pid)
      halt_ok
    end

    # 删除整月商户数据汇总
    get '/delete_merchant_summary' do
      pooul_superuser_only!
      pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" act=delete w_date=' + params[:w_date].to_s + ' ruby make_merchant_summary.rb')
      Process.detach(pid)
      halt_ok
    end

    # 执行应收账单的罚息违约金计算
    get '/punish_credit_order' do
      pooul_superuser_only!
      halt_err :pm_id_blank if params[:pm_id].blank?
      pid = spawn('JASON_ENV="' + MyEnv.config[:stage] + '" pm_id="' + params[:pm_id] + '" ruby punish_credit_orders.rb')
      Process.detach(pid)
      halt_ok
    end

    post '/pay_orders' do
      pm = Merchant.find(@t[:platform_merchant_id])
      tm = Merchant.where('cmbc_yq.old_merchant_id' => @t.delete(:old_merchant_id)).first

      q = @t.slice(:pay_type).merge(merchant_id: pm._id)
      pr = PayRoute.enabled.where(q).sample
      
      #商户的结算费率的获取
      rate = tm.pay_rates(@t[:pay_type])

      tenant_trade_fee = calc_trade_fee(@t[:total_fee], rate[:tenant_settle_rate])
      platform_trade_fee = calc_trade_fee(@t[:total_fee], rate[:platform_settle_rate])

      @t.merge!({
        nonce_str: nonce_str,
        sub_mch_id: pr[:channel_mch_id],
        trade_state: 0,
        refund_fee: 0,
        merchant_id: tm._id,
        body: '帝王收款',
        trade_info: '支付成功, SUCCESS,OK',
        tenant_settle_rate: rate[:tenant_settle_rate],
        tenant_trade_fee: tenant_trade_fee,
        tenant_settle_fee: @t[:total_fee] - tenant_trade_fee,
        platform_settle_rate: rate[:platform_settle_rate],
        platform_trade_fee: platform_trade_fee,
        platform_settle_fee: @t[:total_fee] - platform_trade_fee
      })

      po = pr.pay_orders.create!(@t, PayOrder.Constget(pr.short_class_name))
      TradeOrder.pay_order_add(po)

      w_date = po.created_at.to_date
      order_info = po.slice(UpstreamDailyBill::PO_FLIST).merge({
        pay_order_id: po._id,
        total_fee: po.total_fee,
        refund_fee: po.refund_fee,
        body: po.body,
        trade_state: @t[:pay_type].start_with?('alipay') ? 0 : 'SUCCESS',
        out_trade_id: po.out_trade_id,
        trade_at: po.created_at,
        w_date: w_date,
        bank_type: po.bank_type,
        partner_mch_id: tm.partner_mch_id,
        short_name: tm.business[:short_name]
      })
      pbs = PooulDailyBillSummary.find_or_create_by!(w_date: w_date, sub_mch_id: po.sub_mch_id, merchant_id: po[:merchant_id], platform_merchant_id: po[:platform_merchant_id])
      pbs.pooul_daily_bill_details.create!(order_info, PooulDailyBillDetail.Constget(pr.short_class_name))

      halt_ok
    end

    # post '/detail' do
    #   PooulDailyBillDetail::Wechat.create!(@t)
    #   halt_ok
    # end

    get '/make_bills' do
      w_date = Date.parse(params[:date])
      PooulDailyBillSummary.make_bills(w_date)

      halt_ok
    end

    get '/clear_pay_orders' do
      PayOrder.where(platform_merchant_id: params[:merchant_id]).destroy_all
      PooulDailyBillDetail.where(platform_merchant_id: params[:merchant_id]).destroy_all
      PooulDailyBillSummary.where(platform_merchant_id: params[:merchant_id]).ne(sub_mch_id: 'cmbc_fund').destroy_all
      halt_ok
    end

    post '/virtual_trans_query' do
      pm = Merchant.find(@t[:merchant_id])
      unless pm.platform_merchant?
        halt_err :not_platform
      end
      yq = pm.yq_config

      from = Date.parse(@t[:from])
      to = Date.parse(@t[:to])

      builder = Nokogiri::XML::Builder.new(:encoding => "GB2312") do |xml|
        xml.CMBC(:header => "100", :version => "100", :security => "none", :lang => "chs", :trnCode => "B2EVirtualAcctTransDetailQry") {
          xml.requestHeader {
            xml.dtClient Time.now.strftime("%Y-%m-%d %H:%M:%S")
            xml.clientId yq[:client_id]
            xml.userId yq[:user_id]
            xml.userPswd yq[:user_password]
            xml.language "chs"
            xml.appId "nsbdes"
            xml.appVer "201"
          }
          xml.xDataBody {
            xml.trnId Time.now.strftime("%Y%m%d%H%M%S")
            xml.cltcookie
            xml.insId Time.now.strftime("%Y%m%d%H%M%S")
            xml.AcNo yq[:acnt_no]
            xml.VirtualAcNo @t[:virtual_ac_no]
            xml.BeginDate from
            xml.EndDate to
            xml.currentIndex 0
            xml.pageSize 15
          }
        }
      end
      puts builder.to_xml

      response = HTTParty.post("#{ yq[:auth_url] }/eweb/b2e/connect.do", body: builder.to_xml)

      puts response

      xml_response = Hash.from_xml(response.body)

      halt_ok data: xml_response
    end

    Dicts = {
      svrId: 'reqSeq',
      virtual_num: 'payeeAccNo',
      acntName: 'payeeAccName',
      type: 'dcFlag',
      amount: 'tran_amount_fee',
      opAcntNo: 'draweeAccNo',
      opAcntName: 'draweeAccName',
      opBankName: 'draweePartyName',
      explain: 'postscript',
      # virtual_num: 'fundAcc',
    }
    post '/yq_cmbc' do
      pm = Merchant.find(@t[:merchant_id])
      unless pm.platform_merchant?
        halt_err :not_platform
      end
      yq = pm.yq_config

      from = Date.parse(@t[:from])
      to = Date.parse(@t[:to])

      cmbc_trans = cmbc_query_trans(yq, from, to)

      cmbc_trans.each do |tran|
        next if tran['type'] == 1
        explain = tran['explain'].to_s.split(':').last.to_s
        ac_no = explain[0, 6]
        if (ac_no =~ /^\d{6}$/) == 0
          trans_time = tran['actDate'] + ' ' + ("#{ tran['timestamp'][0, 2] }:#{ tran['timestamp'][2, 2] }:#{ tran['timestamp'][4, 2] }")
          tran_at = Time.parse(trans_time).to_i
          merchant = Merchant.where(platform_merchant_id: pm._id, 'cmbc_yq.virtual_ac_no' => ac_no).first
          if merchant
            doc = {
              reqSeq: tran['svrId'],
              acntNo: yq[:acnt_no],
              payeeAccName: nil,
              dcFlag: tran['type'],
              tran_amount_fee: tran['amount'].to_d * 100,
              draweeAccNo: tran['opAcntNo'],
              draweeAccName: tran['opAcntName'],
              draweePartyName: tran['opBankName'],
              postscript: tran['explain'],
              payeeAccNo: merchant.dig(:cmbc_yq, :virtual_num),
              fundAcc: merchant.dig(:cmbc_yq, :virtual_num),
              merchant_id: merchant._id,
              platform_merchant_id: merchant.platform_merchant_id,
              tran_at: tran_at,
              created_at: tran_at
            }
            fund = CmbcFund.create! doc rescue nil
          else
            Debug.log(ac_no: ac_no)
          end
        end
      end

      halt_ok data: cmbc_trans
    end

    get '/clear_yq' do
      CmbcFund.where(platform_merchant_id: params[:merchant_id]).destroy_all
      PooulDailyBillSummary.where(platform_merchant_id: params[:merchant_id], sub_mch_id: 'cmbc_fund').destroy_all
      halt_ok
    end

    def cmbc_query_trans(yq, from, to) #银企直联明细查询
      # result = cmbc_query_trans_loop(day, 0, 800)
      # puts result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo').count

      loop_num = 20
      cmbc_trans = []
      first_result = cmbc_query_trans_loop(yq, from, to, 0, (loop_num + 1))
      if first_result['CMBC']['responseHeader']['status']['code'] == '0' && first_result['CMBC']['responseHeader']['status']['message'] == 'ok'
        all_num = first_result['CMBC']['xDataBody']['allNum'].to_i
        # puts all_num
        if all_num > loop_num
          cmbc_trans = first_result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo')
          # 如果总数比我们设定的循环数要多，就开始循环获取剩余的数据
          (all_num / loop_num + 1).times do |i|
            next if i == 0
            new_result = cmbc_query_trans_loop(yq, from, to, (loop_num * i + 1), ((loop_num * (i + 1)) + 1))
            info = new_result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo')
            if info.present?
              info = info.is_a?(Hash) ? [info] : info.to_a
              cmbc_trans += info
            end
          end
        else
          info = first_result['CMBC']['xDataBody']['dtlList']&.[]('dtlInfo')
          cmbc_trans = info.is_a?(Hash) ? [info] : info.to_a
        end
      end
      # puts cmbc_trans.count
      cmbc_trans
    end

    def cmbc_query_trans_loop(yq, from, to, start_no, end_no) #银企直联明细查询 循环
      builder = Nokogiri::XML::Builder.new(:encoding => "GB2312") do |xml|
        xml.CMBC(:header => "100", :version => "100", :security => "none", :lang => "chs", :trnCode => "qryDtl") {
          xml.requestHeader {
            xml.dtClient Time.current.strftime("%Y%m%d%H%M%S")
            xml.clientId yq[:client_id]
            xml.userId yq[:user_id]
            xml.userPswd yq[:user_password]
            xml.language "chs"
            xml.appId "nsbdes"
            xml.appVer "201"
          }
          xml.xDataBody {
            xml.trnId Time.current.strftime("%Y%m%d%H%M%S")
            xml.cltcookie
            xml.acntNo yq[:acnt_no]
            xml.dateFrom from
            xml.dateTo to
            xml.startNo start_no
            xml.endNo end_no
            xml.typeCode "0"
          }
        }
      end

      begin
        response = HTTParty.post("#{ yq[:auth_url] }/eweb/b2e/connect.do", body: builder.to_xml)
      rescue Exception => e
        op = -> {
          Pony.mail(
            :to      => 'support@pooul.cn',
            :subject => '银企直连连接失败',
            :body    => "拉取智能账簿失败, 环境: #{ MyEnv.config[:stage] }, 错误信息: #{ e.message }",
          )
        }

        cb = ->(*_args) { 'succ' }
        eb = ->(ex) { 'fail' }

        EM.defer op, cb, eb
      end
      response_body = response.body.sub('<?xml version="1.0" encoding="GB2312"?>', '<?xml version="1.0" encoding="GBK"?>')

      xml_response = Hash.from_xml(response_body)
    end

    # # merchant_config删除掉
    # get '/delete_merchant_config' do
    #   MerchantConfig.destroy_all
    # end

    # # 批量改merchant_config
    # get '/merchant_config' do
    #   halt_err msg: '必须传page' unless params[:page].to_i > 0
    #   Merchant.asc(:created_at).skip(1000 * (params[:page].to_i - 1)).limit(1000).each do |s|
    #     if s.pooul_merchant?
    #       s.create_merchant_config(desc: 1, template_id: 1)
    #     elsif s.partner_merchant?
    #       s.create_merchant_config(desc: 1, template_id: 1)
    #     elsif s.comm_merchant?
    #       s.create_merchant_config(desc: 0, template_id: 4)
    #     elsif s.tenant_merchant?
    #       s.create_merchant_config(desc: 0, template_id: 3)
    #       # pm = s.platform_merchant
    #       # s.create_merchant_config(
    #       #   desc: 0,
    #       #   template_id: 3,
    #       #   level: ((s.my_level - pm.my_level) rescue 0)
    #       # )
    #     elsif s.platform_merchant?
    #       s.create_merchant_config(desc: 1, template_id: 2)
    #     end
    #   end

    #   halt_ok
    # end

    # 删除trade_orders
    get '/clear_trade_orders' do
      TradeOrder.destroy_all
      halt_ok
    end
    get '/clear_trade_orders_internal' do
      TradeOrder::Income::InternalTransfer.destroy_all
      TradeOrder::Expend::InternalTransfer.destroy_all
      halt_ok
    end

    # 批量添加trade_orders
    get '/trade_order/internal' do
      InternalTransfer.all.each do |s|
        TradeOrder.internal_transfer_add s
      end
      halt_ok
    end
    get '/trade_order/cmbc_fund' do
      halt_err msg: '必须传page' unless params[:page].to_i > 0
      CmbcFund.asc(:created_at).skip(1000 * (params[:page].to_i - 1)).limit(1000).each do |s|
        TradeOrder.cmbc_fund_add s rescue nil
      end

      halt_ok data: CmbcFund.count
    end
    get '/trade_order/pay_order' do
      halt_err msg: '必须传page' unless params[:page].to_i > 0
      PayOrder.in(trade_state: [0, 1]).asc(:created_at).skip(1000 * (params[:page].to_i - 1)).limit(1000).each do |s|
        TradeOrder.pay_order_add s rescue nil
      end

      halt_ok data: PayOrder.in(trade_state: [0, 1]).count
    end
    get '/trade_order/refund_order' do
      RefundOrder.in(refund_status: [0, 1]).all.each do |s|
        TradeOrder.refund_order_add s rescue nil
      end
      halt_ok
    end
    get '/trade_order/refund_order_succ' do
      RefundOrder.where(refund_status: 0).all.each do |s|
        TradeOrder.refund_order_succ s
      end
      halt_ok
    end

  end
end
