# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class Url_Cms_CustomerUsers < AppBase
    
    before do
      pooul_user_only!
    end
    
    # # 删除
    # delete '/:id' do |id|
    #   CustomerUser.find(id).destroy
    #   halt_ok
    # end

    # 创建
    post '/?' do
      halt_err :password_format_err if @t[:password].present? && !(PasswordRegexp.match(@t[:password]))
      d = User::CustomerUser.create! @t
      halt_ok data: d
    end
    
    # 修改
    put '/:id' do |id|
      halt_err :password_format_err if @t[:password].present? && !(PasswordRegexp.match(@t[:password]))
      d = User::CustomerUser.find(id).tap { |e| e.update! @t }
      halt_ok data: d
    end
    
    # 查询
    get '/:id' do |id|
      d = User::CustomerUser.find(id)
      halt_ok data: d
    end
    
    # 列表
    # ?last_id=**&page_size=***&order=***
    post '/search' do
      d = User::CustomerUser
      if @t && @t[:lock_status].present?
        if @t.delete(:lock_status) == '1'
          d = d.where(lock: { '$gte' => 5 })
        else
          d = d.where(lock: { '$lt' => 5 })
        end
      end
      d = d.where(@t)
      data = page(d)
      mids = data.pluck(:curr_merchant_id).uniq.compact_blank
      names = Merchant.in(_id: mids).pluck('id', 'business.short_name').to_h
      parent_ids = Merchant.in(_id: mids).pluck(:id, :parent_id).to_h
      parent_names = Merchant.in(_id: parent_ids.values).pluck('id', 'business.short_name').to_h
      data = data.map { |d|
        if d[:curr_merchant_id]
          d.merge!({
            curr_merchant_short_name: names[d[:curr_merchant_id]]['short_name'],
            curr_merchant_parent_short_name: parent_names[parent_ids[d[:curr_merchant_id]]]['short_name'],
          })
        end
        d
      }
      halt_ok data: data
    end

    # put '/:id/enable_disable/:true_false', mustermann_opts: {capture: {true_false: ['true', 'false']}} do |id, s|
    put ENABLE_DISABLE_PATTERN do |id, s|
      User::CustomerUser.find(id).tap { |e| s.true? ? e.enable : e.disable }
      halt_ok
    end
  
  end
end
