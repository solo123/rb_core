# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns

  class Url_V2_Notifies < AppBase

    get '/wechat_mpnotify' do
      token = 'pooulmptoken'

      puts params

      str = [token, params[:timestamp], params[:nonce]].sort.join
      puts Digest::SHA1.hexdigest(str) == params[:signature]

      halt params[:echostr]
    end

    post '/wechat_mpnotify' do
      # puts '111'
      s = request.body
      # puts s.strip.xml?
      ha = Hash.from_simple_xml(s)
      # puts ha
      # puts get_body_raw.auto_parsed!

      openid = ha[:FromUserName]

      access_token = SysConfig.first[:access_token]
      # puts access_token

      url = "https://api.weixin.qq.com/cgi-bin/user/info?access_token=#{ access_token }&openid=#{ openid }&lang=zh_CN"
      result = HTTParty.get(url)
      # puts result

      halt ''
    end

    def self.url_for(model)
      # "ns/pay_order/wechats"
      "#{MyEnv.https_prefix}/v2/notifies/#{model.class.name.tableize}/#{model.id}"
    end

    # order_model_name = pay_order|refund_order
    post '/ns/:o_name/wechats/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 支付宝 notify_id
    # application/x-www-form-urlencoded;text/html;charset=utf-8
    post '/ns/:o_name/alipays/:oid' do |oname, oid|
      # Debug.log title: 'alipay_notify', body: get_body_raw, oname: oname, oid: oid
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # {
    #   "POSID"=>"028430224",
    #   "BRANCHID"=>"442000000",
    #   "ORDERID"=>"5be2ebfd01c911586c8a47b9",
    #   "PAYMENT"=>"3.33",
    #   "CURCODE"=>"01",
    #   "REMARK1"=>"Alex",
    #   "REMARK2"=>"remark2",
    #   "ACC_TYPE"=>"12",
    #   "SUCCESS"=>"Y",
    #   "TYPE"=>"1",
    #   "REFERER"=>"",
    #   "CLIENTIP"=>"11.168.64.155",
    #   "SIGN"=>"4a2a766f3cdd86d2068397019602b22c0f81042f2d6789abda1601173f79cc26a717520c4cb7c2f8462e57a3684840a128f3bcdc3014a482328a6c865088ffdf77dec0e39b98e01ad45ae6bc259246f3484437e474499b014e43ee51d79d112d0d72912be75f8c7adaf40201bf273df714f87c800bdfe7080bb47470a8c44a0b"
    # }
    # ccb的notify，建行发过来的全是带在 ? 后面的
    post '/ns/:oname/ccb/:oid' do |oname, oid|
      # order_id = oid == 'notify' ? params[:ORDERID] : oid
      o = Ns.Constget(oname).find(params[:ORDERID])
      # o.notified(oname, params.except(:oname, :oid).to_json)
      o.receive_notified(oname, params.except(:oname, :oid).to_json)
    # ensure
    #   halt o.notify_ack
    end

    # cmbc小微的通知
    post '/ns/:oname/cmbcs/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 中付的通知
    post '/ns/:oname/zfs/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 中投
    post '/ns/:oname/zts/:oid' do |oname, oid|
      body = get_body_raw.split('&')[0][5..-1]
      o = Ns.Constget(oname).find(oid)
      if oname == 'refund_order'
        o = o.pay_order
      end
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, CGI.unescape(body))
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 云卓的全部通知，包括普通支付和刷卡
    post '/ns/pay_order/yzs/notify' do
      @t = get_body_json!
      if @t[:event] == 'Echo'
        # 验证通知地址
        PayRoute::Yz.verify(@t[:content], @t[:signature])
        content = Json(PayRoute::Yz.decrypt(@t[:content]))
        data = {
          pong: content[:ping]
        }
        encrypt_data = PayRoute::Yz.encrypt(data.to_json)
        sign_data = PayRoute::Yz.sign(Base64.strict_decode64(encrypt_data))
        body = {
          devId: 'NJUiQmQr',
          content: encrypt_data,
          signature: sign_data
        }
        content_type :json
        halt body.to_json
      else
        # 正常通知
        if PayRoute::Yz.verify(@t[:content], @t[:signature])
          content = Json(PayRoute::Yz.decrypt(@t[:content]))
          content[:trades].uniq { |t| t[:outTransId] }.each do |trade|
            begin
              oname = trade[:tradeTypeId] == 1 ? 'pay_order' : 'refund_order'
              o = Ns.Constget(oname).where(_id: trade[:outTransId]).first
              next if Response::Yz.Constget(oname + '_notified').where(pay_order_id: (o.try(:pay_order_id) || o.id)).first.present?
              o.receive_notified(oname, trade.merge(event: 'ArrayNotify', pay_order_id: (o.try(:pay_order_id) || o.id)).to_json) if o
            rescue
              Debug.log(title: 'yz_notify_err', body: trade)
              next
            end
          end
          content_type :json
          halt 'SUCCESS'
        else
          content_type :json
          halt 'ERROR'
        end
      end
    end

    # 云卓
    post '/ns/:oname/yzs/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 通联
    post '/ns/:oname/tls/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 中投分账
    post '/ns/:oname/ztfzs/:oid' do |oname, oid|
      body = get_body_raw[5..-1]
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, CGI.unescape(body))
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 中投分账(外部)
    post '/ns/:oname/ztfzouts/:oid' do |oname, oid|
      body = get_body_raw[5..-1]
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, CGI.unescape(body))
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 汇卡
    post '/ns/:oname/hicards/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 嘉联
    post '/ns/:oname/jls/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      # halt o.notify_ack
      ret = { retCode: 'success' }
      content_type :json
      halt ret.to_json
    end

    # 智付
    post '/ns/:oname/zhifus/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      # halt o.notify_ack
      halt o.notify_ack
    end

    # 广州结算中心
    post '/ns/:oname/gzjszx/:oid' do |oname, oid|
      if oname == 'pay_order'
        o = Ns.Constget(oname).find_by(self_trade_id: oid)
      else
        ro = Ns.Constget(oname).find_by(self_refund_id: oid)
        o = ro.pay_order
      end
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      halt o.notify_ack
    end

    # 微企付
    post '/ns/:oname/wqfs/:oid' do |oname, oid|
      o = Ns.Constget(oname).find(oid)
      # o.notified(oname, get_body_raw)
      o.receive_notified(oname, get_body_raw)
    ensure
      # cancel_all_cb
      # halt o.notify_ack
      resp = { retcode: 0, retmsg: 'OK' }
      content_type :json
      halt resp.to_json
    end

  end
end

__END__
支付宝：
当商户收到服务器异步通知并打印出success时，服务器异步通知参数notify_id才会失效。也就是说在支付宝发送同一条异步通知时（包含商户并未成功打印出success导致支付宝重发数次通知），服务器异步通知参数notify_id是不变的。

退款状态包含：
1、REFUND_SUCCESS：退款成功，分两种情况
全额退款情况：trade_status= TRADE_CLOSED，而refund_status=REFUND_SUCCESS
非全额退款情况：trade_status= TRADE_SUCCESS，而refund_status=REFUND_SUCCESS
2、REFUND_CLOSED：退款关闭


2. 状态说明
WAIT_BUYER_PAY ：交易创建，等待买家付款

TRADE_CLOSED ：在指定时间段内未支付时关闭的交易或在交易完成全额退款成功时关闭的交易

TRADE_SUCCESS：商户签约的产品支持退款功能的前提下，买家付款成功

TRADE_FINISHED：商户签约的产品不支持退款功能的前提下，买家付款成功；或者，商户签约的产品支持退款功能 的前提下，交易已经成功并且已经超过可退款期限。
