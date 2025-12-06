#frozen_string_literal: true

module Ns
  class Url_Cms_PushMessages < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      PushMessage.create!(@t)
      halt_ok
    end

    # 查询
    post '/search' do
      halt_err :not_platform unless curr_merchant.platform_merchant?
      qable = PushMessage.where(merchant_id: curr_mid).where(@t)

      halt_ok data: page_by_created_at(qable)
    end

    # 查询入驻收到的single_messages
    post '/single_messages/search' do
      qable = SingleMessage.where(merchant_id: curr_mid).where(@t)

      halt_ok data: page_by_created_at(qable)
    end

    # 查询单条push_message
    get '/:id' do |id|
      halt_err :not_platform unless curr_merchant.platform_merchant?

      push_message = PushMessage.find(id)
      halt_err :not_platform unless push_message.merchant_id == curr_mid

      halt_ok data: { push_message: push_message, single_messages: push_message.single_messages }
    end

    # 查询单条single_message
    get '/single_messages/:id' do |id|
      single_message = SingleMessage.find(id)

      halt_ok data: single_message
    end

    # 更新single_message已读
    put '/single_messages/:id' do |id|
      single_message = SingleMessage.find(id)
      single_message.update(@t.slice(:read_status))

      halt_ok
    end

  end
end
