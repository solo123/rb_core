#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Sys < AppBase
    # * * * * * /usr/bin/curl http://gateway-test.pooulcloud.cn/sys/job_process?run_by_crontab=1 >/dev/null 2>&1
    get '/job_process' do
      # NotifyJob.scan_and_start

      time_marked!
      doc = {}
      i = 1
      loop do
        job = Job.fetch_one_and_start
        break if job.nil?
        (doc[job.class.name] ||= []) << job.id #push job_id
        break if i > 30
        i += 1
      end

      Debug.log doc.time_elapsed!(self) if doc.present?
      halt_ok data: doc, msg: 'batch processing done!'
    end

    get '/mp_at' do
      halt_ok data: SysConfig.first.slice(:access_token, :access_token_snb)
    end

    # */3 * * * * /usr/bin/curl http://api-dev.pooul.com/sys/refresh_mp_at?run_by_crontab=1
    get '/refresh_mp_at' do
      if MyEnv.config[:stage] == 'development'
        url = 'http://api.pooul.com/sys/mp_at'
        d = Json(HTTParty.get(url).body)[:data]
        SysConfig.first.update(access_token: d[:access_token], access_token_snb: d[:access_token_snb])
      else
        url = 'https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=wx26a0ffd6bfa99df7&secret=e1ce63028aa86c8bea7992cadf72608d'
        r = Json(HTTParty.get(url).body)
        if r[:errcode]
          Debug.log(title: 'refresh_mp_at_err', appid: 'wx26a0ffd6bfa99df7', r: r)
        else
          SysConfig.first.update(access_token: r[:access_token])
        end
        url = 'https://api.weixin.qq.com/cgi-bin/token?grant_type=client_credential&appid=wx0aa3362326db7baf&secret=970e0a5aaa21caf17a18842d9f9a5842'
        r = Json(HTTParty.get(url).body)
        if r[:errcode]
          Debug.log(title: 'refresh_mp_at_err', appid: 'wx0aa3362326db7baf', r: r)
        else
          SysConfig.first.update(access_token_snb: r[:access_token])
        end
      end
      halt_ok
    end

    # 01 00 * * * /usr/bin/curl http://api-dev.pooul.com/sys/refresh_user_lock?run_by_crontab=1
    get '/refresh_user_lock' do
      halt_ok data: User.where({}).update_all(lock: 0)
    end

    get '/public_key' do
      halt_ok data: RsaKey.sys_key(:public_key).to_s
    end

    # 5 22 * * * /usr/bin/curl http://gateway.pooulcloud.cn/sys/t0_timeout?run_by_crontab=1 >/dev/null 2>&1
    get '/t0_timeout' do
      Settlement.where(s_date: Date.current, status: 'new').each do |d|
        d.set_t0_status status: 'timeout'
      end
      halt_ok
    end

    # * * * * * /usr/bin/curl http://json.pooulcloud.cn/sys/
    get '/exec_notify_job' do
      halt_ok data: NotifyJob.scan_and_start
    end

    # * * * * * /usr/bin/curl https://api-dev.pooul.com/sys/exec_sms_job
    get '/exec_sms_job' do
      time_marked!
      doc = { title: 'exec_sms_job' }
      i = 0
      loop do
        job = SmsJob.fetch_one_and_start
        break if job.nil?
        (doc[job.class.name] ||= []) << job.id #push job_id
        break if i > 300
        i += 1
      end
      doc.merge!({ title: 'exec_sms_job_process', count: i }) if i > 0

      Debug.log doc.time_elapsed!(self) if doc.present?
      halt_ok data: doc, msg: 'batch processing done!'
    end

    # USERPAYING 每分钟自动查
    # * * * * * /usr/bin/curl http://json.pooulcloud.cn/sys/query6?run_by_crontab=1 >/dev/null 2>&1
    get '/query6' do
      i = j = l = m = 0

      PayOrder.gt(created_at: 5.minutes.ago).where(trade_state: 6).each do |pay_order|
        pay_order.pay_query
        i += 1
      end

      PayOrder.where(time_expire: nil, :pay_type.ne => 'ecp.transfer').where(created_at: 10.minutes.ago..5.minutes.ago).where(trade_state: 6).each do |pay_order|
        pay_order.micro_pay? ? pay_order.pay_reverse : pay_order.pay_close
        j += 1
      end
      # 转账支付过期订单自动关
      PayOrder.where(:time_expire.ne => nil, pay_type: 'ecp.transfer', trade_state: 6).lt(time_expire: Time.current).each do |pay_order|
        pay_order.pay_close
        l += 1
      end
      # 转账支付订单金额够了就自动核销
      PayOrder.where(pay_type: 'ecp.transfer', :trade_state.in => [0, 8], writeoff_state: nil).each do |pay_order|
        pay_order.writeoff
        m += 1
      end

      halt_ok msg: "launching: #{i} query, #{j} close, #{l} ecp transfer close #{m} ecp transfer writeoff", notify_job_exec: NotifyJob.scan_and_start
    end

    # * * * * * /usr/bin/curl http://json.pooulcloud.cn/sys/refund_order_query6?run_by_crontab=1 >/dev/null 2>&1
    get '/refund_order_query6' do
      i = j = k = l = m = 0

      RefundOrder.gt(created_at: 5.minutes.ago).where(refund_status: 1).each do |refund_order|
        refund_order.pay_order.refund_query(refund_order: refund_order)
        k += 1
      end

      halt_ok msg: "#{k} refund query", notify_job_exec: NotifyJob.scan_and_start
    end

    get '/query_pre_orders' do
      i = j = 0

      PreOrder.lt(time_expire: Time.current).in(pre_state: [-1, 6]).each do |pre_order|
        pre_order.update(pre_state: 3)
        i += 1
      end

      PreOrder.where(pre_state: 0).where(succ_at: 10.minutes.ago..5.minutes.ago).each do |pre_order|
        pay_orders = pre_order.pay_orders.where(trade_state: 0).desc(:created_at)
        succ_count = pay_orders.count
        if succ_count > 1
          pay_orders.each_with_index do |o, idx|
            next if idx == succ_count - 1 # 最后一条不需要退掉
            k = RefundOrder.Constget(o.short_class_name)
            doc = o.slice(:pay_route_id, :pay_type).merge({
              merchant_id: o.merchant_id,
              mch_trade_id: o.mch_trade_id,
              mch_refund_id: o.mch_trade_id + '.refund',
              refund_fee: o.total_fee
            })
            ro = o.refund_orders.create!(doc, k)
            o.refund(refund_order: ro)
            j += 1
          end
        end
      end

      halt_ok msg: "pre_order launching: #{i} close, #{j} refund"
    end

    # 查找5分钟以内支付成功的预下单，如果没有生成通知，则辅助生成一下
    get '/pre_orders_add_notify' do
      preo_ids = PreOrder.where(pre_state: 0, :notify_url.ne => nil).where(succ_at: 5.minutes.ago..1.minutes.ago).pluck(:id)
      job_preo_ids = NotifyJob.in(pre_order_id: preo_ids).pluck(:pre_order_id).uniq
      (preo_ids - job_preo_ids).each do |id|
        PreOrder.find(id).pre_order_notified
      end
      halt_ok msg: "preo_ids count: #{ preo_ids.count.to_s }, job_preo_ids count: #{ job_preo_ids.count.to_s }"
    end

    get '/query_withdraw' do
      i = 0
      Withdraw.gt(created_at: 5.minutes.ago).where(status: 1).each do |w|
        w.query
        i += 1
      end
      halt_ok msg: "withdraw launching: #{i} query_withdraw"
    end

    # 00 10,16 * * * /usr/bin/curl http://api-dev.pooul.com/sys/query_credit_orders?run_by_crontab=1
    get '/query_credit_orders' do
      conds = [
        # { expire_at: (Date.current + CreditOrder::WARN.days) },
        { expire_at: Date.current + 3.days },
        { expire_at: Date.current + 2.days },
        { expire_at: Date.current + 1.days },
        { expire_at: Date.current },
        # { expire_at: Date.current - 1.days },
        # { expire_at: Date.current - 2.days },
        # { expire_at: Date.current - 3.days },
        { :expire_at.lt => Date.current },
      ]
      i = 0
      CreditOrder.where(status: -1).or(*conds).each do |co|
        config = co.merchant.platform_merchant.merchant_config
        if config.try(:new_sms)
          # 新的短信模块
          if co.merchant.owner[:mobile].present?
            SmsJob.make_job(mobile: co.merchant.owner[:mobile], sms_type: 2, merchant_id: co.merchant.id, co_id: co.id)
          end
        else
          # 老的短信模块
          warn_days = config.try(:warn_days).to_a
          warn_times = config.try(:warn_times).to_a
          now = Time.current.strftime('%H').to_i > 12 ? 16 : 10
          if (warn_days.include?((co.expire_at - Date.current).to_i) || (warn_days.include?(10000) && (co.expire_at - Date.current).to_i < 0)) && warn_times.include?(now)
            co.notice
            i += 1
          end
        end
      end

      halt_ok msg: "launching: #{i} query_credit_orders"
    end

    # 00 18 * * * /usr/bin/curl http://api-dev.pooul.com/sys/check_ztfz_bills?run_by_crontab=1
    get '/check_ztfz_bills' do
      d = Debug.where(title: 'ztfz_pull_bills_end').desc(:id).first
      w_date = Date.current
      q = { year: w_date.year, month: w_date.month, day: w_date.day }
      ztfz_settle = Calendar.where(q).first.try(:ztfz_settle)
      if ztfz_settle && d.created_at.strftime('%F') != w_date.strftime('%F')
        Pony.mail(
          :to      => 'gaobinghua@pooul.cn,zyq@pooul.cn,liuruiping@pooul.cn,zenghui@pooul.cn,zhangsimin@pooul.cn',
          :subject => "严重：环境: #{ MyEnv.config[:stage] }，中投分账对账单6点未完成对账",
          :body    => "中投分账对账单6点未完成对账，当前日期：#{ w_date.strftime('%F') }，上次对账完成日期：#{ d.created_at.strftime('%F') }",
        )
      end
      halt_ok
    end

    # 01 00 * * * /usr/bin/curl http://api-dev.pooul.com/sys/penalty_credit_orders?run_by_crontab=1
    # get '/penalty_credit_orders' do
    #   i = 0
    #   CreditOrder.where(status: -1, :expire_at.lt => Date.current).each do |co|
    #     penalty_rate = co.merchant.platform_merchant.merchant_config.try(:penalty_rate).to_i
    #     if penalty_rate > 0 && co.capital_fee.to_i > 0
    #       penalty_fee = calc_trade_fee(co.capital_fee.to_i, penalty_rate)
    #       unless co.repay_fee > 0 # 20200222 货拉拉新需求，如果已经还过钱了，就不用计息了
    #         co.update(penalty_fee: co.penalty_fee.to_i + penalty_fee)
    #         i += 1
    #       end
    #     end
    #   end

    #   halt_ok msg: "launching: #{i} penalty_credit_orders"
    # end

    # 01 00 * * * /usr/bin/curl http://api-dev.pooul.com/sys/cancel_credit_orders?run_by_crontab=1
    get '/cancel_credit_orders' do
      mcs = MerchantConfig.where(co_over_cancel: true).all
      i = 0
      if mcs.present?
        mcs.each do |mc|
          m = Merchant.find(mc.merchant_id)
          CreditOrder.in(merchant_id: (m.descendant_ids << m.id)).where(repay_fee: 0, status: -1, :expire_at.lt => Date.current).each do |co|
            co.update!(status: 3)
            i += 1
          end
        end
      end

      halt_ok msg: "launching: #{i} cancel_credit_orders"
    end

    # 帝王的智能账簿 需要10分钟拉取一次数据
    get '/query_net_sliver' do
      # doc = {
      #   from: Time.current.yesterday.strftime('%F'),
      #   to: Time.current.strftime('%F')
      # }
      # url = 'https://api.pooul.com/cms/migrate/yq_cmbc'
      # HTTParty.post(url, body: doc.to_json, headers: { 'content-type' => 'application/json', 'Authorization' => 'f2dc731b44c6a6cf85b052ef70080d05f9f8284e' })
      # halt_ok data: doc

      doc = {
        from: Time.current.yesterday.strftime('%F'),
        to: Time.current.strftime('%F'),
        merchant_id: (params[:env] == 'pro' ? '6745533341896431' : '6795143518689787')
      }
      url = params[:env] == 'pro' ? 'https://api.pooul.com/cms/migrate/yq_cmbc' : 'https://api-dev.pooul.com/cms/migrate/yq_cmbc'
      resp = HTTParty.post(url, body: doc.to_json, headers: { 'content-type' => 'application/json' })
      # begin
      #   resp = HTTParty.post(url, body: doc.to_json, headers: { 'content-type' => 'application/json' })
      # rescue Exception => e
      #   op = -> {
      #     Pony.mail(
      #       :to      => 'support@pooul.cn',
      #       :subject => '银企直连连接失败',
      #       :body    => "拉取智能账簿失败, 环境: #{ MyEnv.config[:stage] },参数: #{ doc }, 错误信息: #{ e.message }",
      #     )
      #   }

      #   cb = ->(*_args) { 'succ' }
      #   eb = ->(ex) { 'fail' }

      #   EM.defer op, cb, eb
      # end
      halt_ok data: doc
    end

    # # 45 9 * * * /usr/bin/curl https://api-dev.pooul.com/sys/pull_bills_to_mg?run_by_crontab=1
    # get '/pull_bills_to_mg' do
    #   UpstreamDailyBill.pull
    #   halt_ok
    # end

    # # 48 9 * * * /usr/bin/curl https://api-dev.pooul.com/sys/make_bills_to_mg?run_by_crontab=1
    # get '/make_bills_to_mg' do
    #   UpstreamDailyBill.make
    #   halt_ok
    # end

    # # 这里是修复对账单数据
    # get '/pull_bill_fix_test' do
    #   w_date = Date.yesterday
    #   ids = UpstreamDailyBill::Ccb.fix_wirte_pooul_bill_test(w_date)

    #   halt_ok data: { legnth: ids.length, ids: ids }
    # end

    # get '/pull_bill_fix' do
    #   w_date = Date.yesterday
    #   UpstreamDailyBill::Ccb.fix_wirte_pooul_bill(w_date)

    #   halt_ok
    # end

    # get '/pull_ccb' do
    #   date = Date.yesterday - 1.day
    #   UpstreamDailyBill::Ccb.download(date)
    #   halt_ok
    # end

    # 这部分是民生小微的手动下载对账单
    get '/pull_cmbc' do
      UpstreamDailyBill::Cmbc.download
      halt_ok
    end

    get '/delete_cmbc' do
      UpstreamDailyBill::Cmbc.destroy_all
      PooulDailyBillDetail::Cmbc.destroy_all
      halt_ok
    end

    get '/make_bills_aa' do
      PooulDailyBillSummary.make_bills
    end

    # 下面是直销银行的任务

    # ?run_by_crontab=1&m_id=xxx&fund_lab_id=1
    get '/pull_prod_info' do
      m = Merchant.find(params[:m_id])
      FundLab.find(params[:fund_lab_id]).get_info(m)
      halt_ok
    end

    # ?run_by_crontab=1&m_id=xxx
    get '/pull_prod_his_info' do
      m = Merchant.find(params[:m_id])
      FundLab.get_his_info(m)
      halt_ok
    end

    get '/pull_perinfo_ques' do
      m = Merchant.find(params[:m_id])
      PerinfoQue.pull_ques(m)
      halt_ok
    end

    get '/pull_risk_ques' do
      m = Merchant.find(params[:m_id])
      RiskQue.pull_ques(m)
      halt_ok
    end

  end
end
