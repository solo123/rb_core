#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com
# require 'byebug' if mac?
#

module Ns
  # /debug
  class Url_Debug < AppBase

    before do
      halt_err :url_err if params[:k] != 'e7bd42b14f9cf8eb14256e73'
    end

    # register Mustermann

    get '/check' do
      h = {
        CHECK_TIME:                 Time.current.to_s,
        APP_ENV:                    ENV['RACK_ENV'],
        'Sinatra::Base.environment' => Sinatra::Base.environment,
        DB_NAME:                    MgCache.database_name,
        TOTAL_COLLECTIONS:          Mongoid.models.size
      }
      # byebug if mac?
      Mongoid.models.sort_by(&:name).each { |m| h[m.collection_name] = m.count }
      halt_ok data: h
    end

    get '/pay_orders/:id' do |id|
      o = PayOrder.find id
      halt_ok merchant: o.merchant, pay_route_used: o.pay_route, trade_logs: TradeLog.where(pay_order_id: o.id).asc(:id)
    end

    get '/info' do
      # t = request.env.select {|k, v| v.is_a? String}
      # puts self.class.name
      # puts self.class.ancestors
      # puts '-----'
      #
      # puts self.methods.sort
      # puts '-----'
      halt_ok(
        # err_msg_table: JS_APP[:err_msg],
        sys_env: ENV.to_h,
        params: params.symbolize_keys,
        request_env: env.each_with_object({}) {|(k, v), h| h[k] = v.is_a?(String) ? v : v.inspect },
        mustermann_opts: settings.mustermann_opts
      )
    end

    T1 = {}
    get '/tt123' do
      T1[Time.current] = rand(10)
      halt_ok data: T1
    end

    get '/t3' do
      h = {d: 12, f: 'abc'}
      m = params.slice(:a,:b, :c).symbolize_keys
      k =  h + m
      puts k
      halt_ok data: [h.class.name, m.class.name, k.class.name]
    end

    get '/show_log' do
      if params[:clear].present?
        ErrLog.delete_all
        AutoIncId.find_or_create_by(_id: 'ErrLog').set next: 0
        redirect to('/show_log')
      end
      # r = ErrLog.limit(20)
      content_type :json
      halt page(ErrLog.all).to_json
    end

    get '/restart' do
      system 'touch %s' % File.join(settings.root, 'tmp/restart.txt')
      halt_ok msg: 'system restart!'
    end

    get '/git_refresh' do
      # system('cd /js/websites/kgcrm/ && git pull')
      halt_ok msg: `cd /js/websites/kgcrm/mobi && git pull`
    end

    get '/b/:model' do |model_name|
      halt_ok data: page(Constget(model_name).all)
      # halt_ok data: page(model_name.classify.constantize.all)
    end

    post '/p/:model' do |model_name|
      extract = @t.extract!(:objectid_keys)
      extract[:objectid_keys].to_a.each do |k|
        @t[k.to_sym] = BSON::ObjectId(@t[k.to_sym])
      end

      if params[:time_start].present? && params[:time_end].present?
        @t.merge!(created_at: params_time_range)
      end

      if model_name.in?(['merchants', 'err_msgs', 'sns_accounts', 'tmp_tokens'])
        halt_ok data: page_by_created_at2(Constget(model_name).where(@t).all).map{ |d|
          d.as_document + { created_at: d.created_at.to_datetime.strftime('%Q').to_i }
        }
      else
        halt_ok data: page(Constget(model_name).where(@t).all).map{ |d| d.as_document }
      end
    end

    post '/p/:model/count' do |model_name|
      extract = @t.extract!(:objectid_keys)
      extract[:objectid_keys].to_a.each do |k|
        @t[k.to_sym] = BSON::ObjectId(@t[k.to_sym])
      end

      if params[:time_start].present? && params[:time_end].present?
        @t.merge!(created_at: params_time_range)
      end

      halt_ok data: Constget(model_name).where(@t).count
    end

    # 重发通知
    get '/retry_job' do
      job = Job.find(params[:id]).update(retry_allowed: 5)
      halt_ok data: job
    end

    get '/breq' do
      halt_ok data: $", path: $:
    end

    post '/debug_msg' do
      titles = @t.delete(:titles) if @t && @t[:titles]
      d = Debug
      d = d.where(:title.in => titles) if titles
      halt_ok data: page(d.where(@t || {}))
    end

    get '/:model_name/:id' do |model_name, id|
      if model_name == 'pay_order'
        po = PayOrder.find(id)
        halt_ok data: po.merge(royalty_params: RoyaltyParam.where(biz_id: po.id))
      else
        halt_ok data: get_inst(model_name, id)
      end
    end

    get '/flist' do
      arr = []
      ObjectSpace.each_object(File) do |f|
        unless f.closed?
          puts "This file is still open: %s: %d\n" % [f.path, f.fileno]
          arr << f.path
        end
      end
      halt_ok data: arr
    end

    post '/collect_err' do
      Debug.log(title: 'minipg_login', res: @t[:res])
      halt_ok
    end

    # 拉中投对账单，限制测试可用
    get '/zt_pull' do
      if MyEnv.config[:stage] == 'development'
        system('JASON_ENV="development" ruby ztfz_pull_bills.rb')
      end
      halt_ok
    end

  end
end
