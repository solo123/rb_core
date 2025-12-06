# Pony.options = {
#   :from => 'noreply@push.pooulcloud.cn',
#   :charset => 'UTF-8',
#   :via => :smtp,
#   :via_options => {
#       :address              => 'smtpdm.aliyun.com',
#       :port                 => '80',
#       :user_name => "noreply@push.pooulcloud.cn",
#       :password => 'iGotoYs5201135',
#       :enable_starttls_auto => false,
#       :openssl_verify_mode => 'none',
#   }
# } if defined?(Pony)
#
Pony.options = {
  :from => 'noreply@push.pooul.com',
  :charset => 'UTF-8',
  :via => :smtp,
  :via_options => {
    :address              => 'smtpdm.aliyun.com',
    :port                 => '80',
    :user_name => 'noreply@push.pooul.com',
    :password => 'MYhx78FaEvjZ',
    :enable_starttls_auto => false,
    :openssl_verify_mode => 'none',
  }
} if defined?(Pony)


__END__
Pony.mail(
    :to => 'jminfo@126.com',
    # :cc => 'cs@themobiyun.com',
    # :reply_to => @t[:email],
    :subject => 'szpl2-用户反馈！',
    :body => 'format("内容：%<content>s\n用户邮箱：%<email>s\n品牌：%<brand>s\n手机号：%<phone>s", doc)'
)


wechat:
AppID: wx039854f9ff682344
AppSecret：f46f0fc1ca93c73a78deeb06072472cb
