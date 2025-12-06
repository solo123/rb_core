# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  BASE_NOTIFY_URL  = MyEnv.https_prefix + '/pay_notifies/%s/%s'
  BASE_CALLBACK_URL  = MyEnv.https_prefix + '/pay_notifies/%s/%s/%s'
  # BASE_NOTIFY_URL  = 'http://gateway-test.pooulcloud.cn/pay_notifies/dianzi/-5'

  class Url_PayNotifies < AppBase

    post '/:pay_route_name/:id' do |pr_name, id|
      raw_body = get_body_raw
      if pr_name == "Tfb"
        raw_body = get_body_raw.to_s.encode('UTF-8', {
            :invalid => :replace,
            :undef   => :replace,
            :replace => '?'
        })
      end
      #puts  "HELLO HERE IS NOTIFY RAW_BODY"
      #puts raw_body
      PayNotifyRaw.create post_body: raw_body
      # warn:
      # 1.消息需要先验签（validate）
      # 2. 是否是重复通知消息？（利用唯一索引去限制）
      begin
        pr  = PayRoute.Constget(pr_name).find(id)
        resp_doc = pr.validated_resp_doc(raw_body, :notify)
        unless resp_doc.nil?
          k = PayNotify.Constget(pr_name)
          pr.pay_notifies.create!({orig_doc: resp_doc}, k).relay
          # k.create!(pay_route_id: id, ).relay
        end
      ensure
        # ensure this should be send back
        halt pr.notify_ack
      end
    end

    get '/:pay_route_name/:id' do |pr_name, id|
      raw_body = params
      PayNotifyRaw.create post_body: raw_body.to_s
      # warn:
      # 1.消息需要先验签（validate）
      # 2. 是否是重复通知消息？（利用唯一索引去限制）
      begin
        pr  = PayRoute.Constget(pr_name).find(id)
        resp_doc = pr.validated_resp_doc(raw_body, :notify)
        unless resp_doc.nil?
          k = PayNotify.Constget(pr_name)
          pr.pay_notifies.create!({orig_doc: resp_doc}, k).relay
          # k.create!(pay_route_id: id, ).relay
        end
      ensure
        # ensure this should be send back
        halt pr.notify_ack
      end
    end


    get '/:pay_route_name/:route/:order' do |pr_name, route, order|
      raw_body = params
      if !params[:p1_MerId]
        order = PayOrder.find(order)
        redirect order.callback_url
      end
      PayNotifyRaw.create post_body: raw_body.to_s
      # warn:
      # 1.消息需要先验签（validate）
      # 2. 是否是重复通知消息？（利用唯一索引去限制）
      begin
        pr  = PayRoute.Constget(pr_name).find(route)
        resp_doc = pr.validated_resp_doc(raw_body, :notify)
        unless resp_doc.nil?
          k = PayNotify.Constget(pr_name)
          pr.pay_notifies.create!({orig_doc: resp_doc}, k).relay
          # k.create!(pay_route_id: id, ).relay
        end
      ensure
        # ensure this should be send back
        halt pr.notify_ack
      end
    end

  end
end

# notify form-url-encoded content
# {
#   :accessOrderNo => "20170412060006132816",
#   :orderDate => "20170412",
#   :orderNo => "58edde98ffea0e78befcca98",
#   :productId => "0104",
#   :respCode => "0000",
#   :respDesc => "SUCCESS",
#   :subMerNo => "923010480010001",
#   :transAmt => "500",
#   :transId => "10"
# }
# pr = PayRoute.find(-5)
# t = PayNotify::Dianzi
# PayNotifyRaw.each do |d|
#   doc = pr.validated_notify_doc(d.post_body)
#   pr.pay_notifies.create(doc, t)
# end

