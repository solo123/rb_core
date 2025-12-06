#frozen_string_literal: true

module Ns
  class Url_Cms_MerchantRelations < AppBase

    before do
      login_required!
    end

    # 创建
    post '/?' do
      if @t[:relation_type_id].present?
        mrt = DataType::MerchantRelation.find(@t[:relation_type_id])
        @t[:relation_type_name] = mrt.name
      end
      pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      if @t[:up_merchant_id].class.to_s === 'String' && @t[:sub_merchant_ids].class.to_s === 'Array'
        @t[:sub_merchant_ids].each do |sub_merchant_id|
          mr = MerchantRelation.create!(@t.slice(:relation_type_id, :relation_type_name, :note, :up_merchant_id).merge({
            sub_merchant_id: sub_merchant_id,
            platform_merchant_id: pm_id,
            op_user_id: curr_uid,
          }))
        end
      elsif @t[:up_merchant_ids].class.to_s === 'Array' && @t[:sub_merchant_id].class.to_s === 'String'
        @t[:up_merchant_ids].each do |up_merchant_id|
          mr = MerchantRelation.create!(@t.slice(:relation_type_id, :relation_type_name, :note, :sub_merchant_id).merge({
            up_merchant_id: up_merchant_id,
            platform_merchant_id: pm_id,
            op_user_id: curr_uid,
          }))
        end
      end
      halt_ok
    end

    # 查询
    get '/?' do
      pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      desc_ids = (curr_merchant.descendant_ids << curr_mid)
      if params[:up_merchant_id].present?
        data = MerchantRelation.where(platform_merchant_id: pm_id, up_merchant_id: params[:up_merchant_id]).map { |d|
          d.as_json.merge(can_operation: d.sub_merchant_id.in?(desc_ids))
        }
      elsif params[:sub_merchant_id].present?
        data = MerchantRelation.where(platform_merchant_id: pm_id, sub_merchant_id: params[:sub_merchant_id]).map { |d|
          d.as_json.merge(can_operation: d.up_merchant_id.in?(desc_ids))
        }
      else
        data = []
      end
      halt_ok data: data
    end

    # 编辑
    put '/:id' do |id|
      if @t[:relation_type_id].present?
        mrt = DataType::MerchantRelation.find(@t[:relation_type_id])
        @t[:relation_type_name] = mrt.name
      end
      pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      MerchantRelation.where(platform_merchant_id: pm_id).find(id).update!(@t.slice(:relation_type_id, :relation_type_name, :note))
      halt_ok
    end

    # 删除
    delete '/:id' do |id|
      pm_id = curr_merchant.platform_merchant? ? curr_mid : curr_merchant[:platform_merchant_id]
      MerchantRelation.where(platform_merchant_id: pm_id).find(id).destroy
      halt_ok
    end
  
  end
end
