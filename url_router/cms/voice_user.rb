# frozen_string_literal: true

module Ns
  class Url_Cms_VoiceUsers < AppBase

    before do
      pooul_user_only!
    end

    # 创建
    post '/?' do
      d = User::VoiceUser.create! @t
      halt_ok data: d
    end

    # 删除
    delete '/:id' do |id|
      User::VoiceUser.find(id).destroy
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      d = User::VoiceUser.find(id).tap { |e| e.update! @t }
      halt_ok data: d
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      User::VoiceUser.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end

    # 获取所有的标签
    get '/tags' do
      d = User::VoiceUser
      d = d.where(tags: params[:tag]) if params[:tag].present?
      halt_ok data: d.pluck(:tags).flatten.compact.uniq
    end

    # 查询
    get '/:id' do |id|
      d = User::VoiceUser.find(id)
      halt_ok data: d
    end

    # 搜索
    post '/search' do
      d = User::VoiceUser
      d = d.where(tags: { '$all' => @t.delete(:tags) }) if @t && @t[:tags].present?
      d = @t.delete(:status).true? ? d.enabled : d.disabled if @t && @t[:status].present?
      halt_ok data: page_by_skip(d.where(@t || {}).asc(:tags))
    end

  end
end
