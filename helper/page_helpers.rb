#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module PageHelpers
    extend ActiveSupport::Concern

    def page(qable)
      # qable = inj_where(qable)
      # qable = qable.all unless qable.is_a?(Mongoid::Criteria)
      # qable.inj_where! params, %i(status) - without
      if params[:sort] == 'asc'
        qable = qable.asc(:id)
      else
        qable = qable.desc(:id) unless qable.options.key?(:sort) #单独处理order_by
      end

      str = params[:last_id]
      if str.present?
        t = str.match?(/\A[0-9a-z]{24}\z/i) ? BSON::ObjectId(str) : str.to_i
        qable = params[:sort] == 'asc' ? qable.gt(id: t) : qable.lt(id: t)
      end

      # c = params[:last_sort_value].to_f
      # qable = qable.lt(sort_value: c) if c > 0

      qable = qable.limit(page_size)
      # qable = page_skip(qable) if params[:page_no].to_i > 0 #fixme: low efficiency
      qable
    end

    def page_by_created_at(qable)
      if params[:sort] == 'asc'
        qable = qable.asc(:created_at)
      else
        qable = qable.desc(:created_at)
      end
      c_at = params[:last_created_at]
      if c_at.present?
        qable = params[:sort] == 'asc' ? qable.gt(created_at: Time.at(c_at.to_i)) : qable.lt(created_at: Time.at(c_at.to_i))
      end
      qable = qable.limit(page_size)
      qable
    end

    def page_by_created_at2(qable)
      if params[:sort] == 'asc'
        qable = qable.asc(:created_at)
      else
        qable = qable.desc(:created_at)
      end
      c_at = params[:last_created_at]
      if c_at.present?
        tc = c_at.to_s.length == 10 ? Time.at(c_at) : DateTime.strptime(c_at, '%Q')
        qable = params[:sort] == 'asc' ? qable.gt(created_at: tc) : qable.lt(created_at: tc)
      end
      qable = qable.limit(page_size)
      qable
    end

    def page_by_sort(qable)
      if params[:sort] == 'asc'
        qable = qable.asc(:sort)
      else
        qable = qable.desc(:sort)
      end
      s_at = params[:last_sort]
      if s_at.present?
        qable = params[:sort] == 'asc' ? qable.gt(sort: s_at.to_i) : qable.lt(sort: s_at.to_i)
      end
      qable = qable.limit(page_size)
      qable
    end

    def page_by_custom(qable)
      params[:sort] ||= 'desc'
      params[:sort_by] ||= 'created_at'

      qable = params[:sort] == 'asc' ? qable.asc(params[:sort_by].to_sym) : qable.desc(params[:sort_by].to_sym)
      # last_at = params[('last_' + params[:sort_by]).to_sym]
      # if last_at.present?
      #   qable = params[:sort] == 'asc' ? qable.gt(params[:sort_by].to_sym => last_at) : qable.lt(params[:sort_by].to_sym => last_at)
      # end
      qable = page_skip(qable)
      qable = qable.limit(page_size)
      qable
    end

    def page_by_custom2(qable)
      params[:sort] ||= 'desc'
      params[:sort_by] ||= 'created_at'

      qable = params[:sort] == 'asc' ? qable.asc(params[:sort_by].to_sym) : qable.desc(params[:sort_by].to_sym)
      # last_at = params[('last_' + params[:sort_by]).to_sym]
      # if last_at.present?
      #   qable = params[:sort] == 'asc' ? qable.gt(params[:sort_by].to_sym => last_at) : qable.lt(params[:sort_by].to_sym => last_at)
      # end
      qable = qable.skip(page_size * (params[:page_no] || 1).to_i)
      qable = qable.limit(page_size)
      qable
    end

    def page_by_skip(qable)
      qable = page_skip(qable)
      qable = qable.limit(page_size)
      qable
    end

    def page_size
      return 10_000 if params[:page_size] == '0'
      (params[:page_size] || 15).to_i.clamp(1, 200)
      # (params[:page_size] || 10).to_i
    end

    #fixme: need to 限制取值的范围
    def page_no
      (params[:page_no] || 1).to_i.clamp(1, 100)
    end

    def page_skip(qable)
      qable.skip page_size * (page_no - 1)
    end

  end
end
