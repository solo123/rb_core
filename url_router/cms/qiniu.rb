#frozen_string_literal: true
#Author: Jason.liu Contact: jminfo@126.com

module Ns
  class Url_Cms_Qiniu < AppBase
    before do
      login_required!
    end

    # https://rdev.pooulcloud.cn/qiniu/down_token?url=http://oncuaqva7.bkt.clouddn.com/a.jpg
    # @return
    # {
    #   code: 0,
    #   msg: "success",
    #   data: "http://oncuaqva7.bkt.clouddn.com/a.jpg?e=1490423923&token=mwy4ThDku0ltbD7Fxu6rSSK7KVlsiC-ieUo3S0ng:xLHwsrWD6_o59Lsrlgl3vZLOX-g=",
    # }
    # get '/down_token' do
    #   halt_ok data: Qiniu.down_token(params[:url])
    # end

    # get '/avatar_token/:uid' do |uid|
    #   p = {
    #       bucket:  'car-pics',
    #       key:     "csapp20/avatars/#{uid}",
    #       cb_body: {type: 'avatar', user_id: uid},
    #       cb_url:  MyEnv.qiniu_cb_url
    #   }
    #   halt_ok data: Qiniu.upload_token_with_cb(**p)
    # end

    get '/upload_token' do
      privs_required! params[:merchant_id], 'Merchant/u'
      p = {
        cb_body: {
          user_id:      curr_uid,
          merchant_id:  params[:merchant_id],
          img_type:     '$(x:img_type)',
          bank_card_id: '$(x:bank_card_id)',
          key:          '$(key)',
          mime_type:    '$(mimeType)'
        },
        cb_url:  MyEnv.https_prefix + WEB_NOTIFY_PATH[:qiniu]
      }
      halt_ok data: Qiniu.upload_token_with_cb(**p)#, debug_doc: p[:cb_body]
    end

    get '/single_token' do
      p = {
        cb_body: {
          zt:           '$(x:zt)',
          merchant_id:  '$(x:merchant_id)',
          snb:          '$(x:snb)',
          wqf:          '$(x:wqf)',
          key:          '$(key)',
          mime_type:    '$(mimeType)'
        },
        cb_url:  MyEnv.https_prefix + WEB_NOTIFY_PATH[:single_qiniu]
      }
      halt_ok data: Qiniu.upload_token_with_cb(**p)#, debug_doc: p[:cb_body]
    end

  end
end
