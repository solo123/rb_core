#frozen_string_literal: true

module Ns
  class Url_Cms_CardBins < AppBase

    before do
      pooul_user_only!
    end

    # 创建
    post '/?' do
      doc = CardBin.create! @t
      halt_ok data: doc
    end

    # 删除
    delete '/:id' do |id|
      CardBin.find(id).destroy
      halt_ok
    end

    # 批量修改
    put '/batch_edit' do
      CardBin.in(_id: @t[:ids]).update_all(@t.slice(:support_zt_quick, :support_ztdf, :support_settle_center))
      halt_ok
    end

    # 修改
    put '/:id' do |id|
      CardBin.find(id).update! @t
      halt_ok
    end

    # 查询
    post '/search' do
      data = CardBin
      data = data.where(bank_name: /#{ @t.delete(:bank_name) }/) if @t && @t[:bank_name].present?
      data = data.where(@t || {})
      halt_ok data: page(data)
    end

    # 初始化
    get '/init' do
      CardBin.where({}).destroy_all
      File.open('script/card_bins.txt', "r") do |f|
        f.each_line do |l|
          data = l.encode('UTF-8', 'GBK').split(' ')
          if data.length > 6
            # 英文银行名
            CardBin.create!({
              organ_code: data[0],
              bank_name: data[1..-5].join(' '),
              card_length: data[-4],
              bin: data[-3],
              is_union: data[-2] == '1',
              card_type: data[-1],
            })
          else
            CardBin.create!({
              organ_code: data[0],
              bank_name: data[1],
              card_length: data[2],
              bin: data[3],
              is_union: data[4] == '1',
              card_type: data[5],
            })
          end
        end
      end
      halt_ok
    end

  end
end
