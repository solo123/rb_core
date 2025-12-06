def notify_verify_ok?
  get_header('Authorization').split(':').last == Qiniu.hmac_sign('/qiniu/notify_me' + "\n" + get_body)
end

def notify_verify_ok?(app)
  # app.get_header('Authorization').split(':').last == hmac_sign(app.env['REQUEST_URI'] + "\n" + app.get_body.to_s ) #application/x-www-form-urlencoded
  app.get_header('Authorization').split(':').last == hmac_sign(app.env['REQUEST_URI'] + "\n") #for application/json
end
