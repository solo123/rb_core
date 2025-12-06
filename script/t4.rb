w_date = Date.yesterday
pr_ids = PayOrder::Alipay.where(created_at: w_date.all_day).ne(trade_state: -1).distinct(:pay_route_id)
ckeys = PayRoute.in(id: pr_ids).distinct(:channel_key)

ckeys.each do |channel_key|

  doc = {
    app_id:         PayOrder::Alipay::AlipayAppId, #pay_route[:sp_appid],
    method:         'alipay.data.dataservice.bill.downloadurl.query',
    sign_type:      'RSA',
    charset:        'utf-8',
    timestamp:      Time.current.strftime('%F %T'),
    version:        '1.0',
    app_auth_token: channel_key, #pay_route[:channel_key], pay_route[:channel_mch_id]文件名 201807BB809f7612823341ac8a4c9ddbfba97C20
    biz_content:    {bill_type: 'trade', bill_date: w_date.to_s}.to_json #Time.current.strftime('%F')
  }
  t   = Json HTTParty.post(PayOrder::Alipay::TargetUrl, body: AlipaySignTools.sign!(doc)).body
  puts t
  sign_ok, resp_doc = AlipaySignTools.verify(t)

  p [sign_ok, resp_doc] #unless sign_ok
end


