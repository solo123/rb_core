#frozen_string_literal: true

module Ns
  class Url_Cms_Items < AppBase

    before do
    end

    ItemType = {
      1 => Item::Merchant,
      2 => Item::TradeOrder,
      3 => Item::PushMessage,
      4 => Item::PayOrder,
      5 => Item::CreditOrder,
    }

    # 创建
    post '/?' do
      login_required!
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(@t[:merchant_id])
      k = ItemType[@t.delete(:item_type)]
      k.create!(@t)
      halt_ok
    end

    # 更新
    put '/:id' do |id|
      login_required!
      # 20200616 add 验证所操作商户是否下级
      i = Item.find(id)
      check_is_internal(i[:merchant_id])
      i.update(@t)
      halt_ok
    end

    # 查询
    post '/search' do
      k = ItemType[@t.delete(:item_type)]
      halt_ok data: k.where(@t).desc(:sort)
    end

    # 查询单个信息
    get '/:id' do |id|
      i = Item.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(i[:merchant_id])
      halt_ok data: i
    end

    # 删除
    delete '/:id' do |id|
      login_required!
      i = Item.find(id)
      # 20200616 add 验证所操作商户是否下级
      check_is_internal(i[:merchant_id])
      i.destroy
      halt_ok
    end

  end
end
