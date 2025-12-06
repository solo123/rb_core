#frozen_string_literal: true
#
module Ns
  class Url_Cms_Notifies < AppBase
    before do
      login_required!
    end

    SEND_TIME = 1544803200
    
    # 获取
    get '/?' do
      privs_required! curr_mid, 'Bill/r'

      mids = poc_merchant.descendant_ids << poc_merchant.id

      jobs = NotifyJob.gt(created_at: Time.at(SEND_TIME)).or(
        { :'jwt_content.data.merchant_id'.in => mids, :status.in => ['new', 'fail'] },
        { :'jwt_content.merchant_id'.in => mids, :status.in => ['new', 'fail'] },
        { :'jwt_content.data.merchant_id'.in => mids, :status => 'pending', :updated_at.lt => 30.seconds.ago },
        { :'jwt_content.merchant_id'.in => mids, :status => 'pending', :updated_at.lt => 30.seconds.ago },
        { :'jwt_content.data.platform_merchant_id'.in => mids, :status.in => ['new', 'fail'] },
        { :'jwt_content.platform_merchant_id'.in => mids, :status.in => ['new', 'fail'] },
        { :'jwt_content.data.platform_merchant_id'.in => mids, :status => 'pending', :updated_at.lt => 30.seconds.ago },
        { :'jwt_content.platform_merchant_id'.in => mids, :status => 'pending', :updated_at.lt => 30.seconds.ago }
      )
      halt_ok data: jobs.map{ |j| j.as_document }
    end

    post '/send' do
      job = NotifyJob.gt(created_at: Time.at(SEND_TIME)).where(_id: params[:job_id]).first
      halt_err :not_found if job.nil?
      mid = job.jwt_content[:data][:merchant_id] if job._type == 'Ns::NotifyJob::PayOrderNotified'
      mid = job.jwt_content[:merchant_id] if job._type == 'Ns::NotifyJob::CmbcFund'
      privs_required! mid, 'Bill/r'
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(mid)

      job.mg_update '$set': {status: 'pending', updated_at: Time.current}, '$inc': {try_allowed: -1}
      job.start

      halt_ok
    end

    post '/send_all' do
      privs_required! curr_mid, 'Bill/r'

      mids = poc_merchant.descendant_ids

      NotifyJob.gt(created_at: Time.at(SEND_TIME)).or(
        { :'jwt_content.data.merchant_id'.in => mids, :status.in => ['new', 'fail'] },
        { :'jwt_content.merchant_id'.in => mids, :status.in => ['new', 'fail'] },
        { :'jwt_content.data.merchant_id'.in => mids, :status => 'pending', :updated_at.lt => 30.seconds.ago },
        { :'jwt_content.merchant_id'.in => mids, :status => 'pending', :updated_at.lt => 30.seconds.ago }
      ).snapshot.each do |job|
        job.mg_update '$set': {status: 'pending', updated_at: Time.current}, '$inc': {try_allowed: -1}
        job.start
      end

      halt_ok
    end

    # 重发通知
    post '/retry_notify' do
      if @t[:biz_type] == 'pay_order'
        d = PayOrder.find(@t[:biz_id])
        NotifyJob.where(pay_order_id: @t[:biz_id]).destroy
        halt_err :notify_url_err if @t[:notify_url].blank?
        d.update!(notify_url: @t[:notify_url])
        d.reload
        d.order_notified('pay_order')
      elsif @t[:biz_type] == 'pre_order'
        d = PreOrder.find(@t[:biz_id])
        NotifyJob.where(pre_order_id: @t[:biz_id]).destroy
        halt_err :notify_url_err if @t[:notify_url].blank?
        d.update!(notify_url: @t[:notify_url])
        d.reload
        d.pre_order_notified
      elsif @t[:biz_type] == 'single_order'
        d = SingleOrder.find(@t[:biz_id])
        NotifyJob.where(single_order_id: @t[:biz_id]).destroy
        halt_err :notify_url_err if @t[:notify_url].blank?
        d.update!(notify_url: @t[:notify_url])
        d.reload
        d.single_order_notified
      else
        d = CmbcFund.find(@t[:biz_id])
        NotifyJob.where(cmbc_fund_id: @t[:biz_id]).destroy
        d.forward_cmbc_notify
      end
      halt_ok
    end

    # 根据业务单号获取通知
    get '/by_biz' do
      jobs = NotifyJob.where("#{params[:biz_type]}_id" => BSON::ObjectId(params[:biz_id]))
      jobs = jobs.where(_type: params[:_type]) if params[:_type]
      halt_ok data: jobs
    end

    # 分销易银行流水普通入账通知，未发送的，走这里发送
    post '/comm_notify' do
      pm = PlatformMerchant.find(@t[:platform_merchant_id])
      halt_err :no_ecp_redund unless d = EcpRedund.where(platform_merchant_id: pm.id, transSeqNo: @t[:transSeqNo]).first
      notify_url = pm&.merchant_config.try(:ecp_notify_url)
      notify_url = pm&.dig(:cmbc_config, :ecp_notify_url) if notify_url.blank?
      halt_err :notify_url_err if notify_url.blank?
      data = {
        reqSeq: d[:transSeqNo],
        reqSeq23: d[:transSeqNo][0...23],
        merchant_id: '',
        fundAcc: '',
        dcFlag: '',
        tranDate: d[:transDate].strftime('%Y%m%d'),
        tranTime: d[:transTime].to_s,
        draweeAccType: '',
        draweePartyId: '',
        draweePartyName: '',
        draweeAccNo: d[:draweeAccNo],
        draweeAccName: d[:rcvAcctName],
        currencyCategory: '',
        tran_amount_fee: d[:amount].to_s.to_cent,
        payeeAccType: '',
        payeePartyId: '',
        payeePartyName: '',
        payeeAccNo: '',
        payeeAccName: d[:payAcctName],
        postscript: '',
        summary: d[:postingText],
        merchantNum: pm.cmbc_config[:ecp_merchant_num],
        tran_at: Time.strptime(d[:transDate].strftime('%Y%m%d') + d[:transTime].to_s, '%Y%m%d%H%M%S'),
        platform_merchant_id: pm.id,
      }
      doc = {
        url:          notify_url,
        jwt_str:      data.to_pooul_jwt,
        jwt_content:  data,
        cmbc_fund_id: nil,
      }
      NotifyJob.Constget(:CmbcFund).push(doc) rescue nil
      halt_ok
    end
  
  end
end
