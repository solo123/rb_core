# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  class SnsAccount
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    # as_json_filter without:, with:
    field :_id, type: String #wechat union id str
    field :access_token, type: String
    field :openid, type: String
    field :unionid, type: String
    field :w_cache, type: Hash
    field :fetch_debug, type: Hash

    belongs_to :user, index: true
    index_unique_sparse :unionid

    class Wechat < self

      # {
      #     "access_token":"ACCESS_TOKEN",
      #     "expires_in":7200,
      #     "refresh_token":"REFRESH_TOKEN",
      #     "openid":"OPENID",
      #     "scope":"SCOPE",
      #     "unionid":"o6_bmasdasdsad6_2sgVt7hMZOPfL"
      # }

      # after_save do |s|
      #   next unless s.user_id_changed?
      #   s.user.update wx_binded: true
      #   BgJob::Sns::WxFetchUinfo.make_job!(
      #       user_id: s[:user_id],
      #       access_token: s[:access_token],
      #       openid: s[:openid]
      #   )
      # end
      #
      # # {
      # #     "openid":"OPENID",
      # #     "nickname":"NICKNAME",
      # #     "sex":1, #1为男性，2为女性
      # #     "province":"PROVINCE",
      # #     "city":"CITY",
      # #     "country":"COUNTRY",
      # #     "headimgurl": "http://wx.qlogo.cn/mmopen/g3MonUZtNHkdmzicIlibx6iaFqAc56vxLSUfpb6n5WKSYVY0ChQKkiaJSgQ1dZuTOgvLLrhJbERQQ4eMsv84eavHiaiceqxibJxCfHe/0",
      # # 用户头像，最后一个数值代表正方形头像大小（有0、46、64、96、132数值可选，0代表640*640正方形头像），用户没有头像时该项为空
      # #     "privilege":[
      # #                  "PRIVILEGE1",
      # #                  "PRIVILEGE2"
      # #              ],
      # #     "unionid": " o6_bmasdasdsad6_2sgVt7hMZOPfL"
      # #
      # # }

      URL = 'https://api.weixin.qq.com/sns/userinfo?access_token=%s&openid=%s&lang=zh_CN'
      def fetch_user_info

        if w_cache.present?
          user.update(w_cache) if user.present?
          yield if block_given?
          return
        end

        url = URL % [access_token, openid]
        AsyncHttp.get(url).notify(self)

        callback do |http|
          r = Json(http.response)
          if r[:errcode].present?
            update fetch_debug: r
          else
            q = {
                sex:        r[:sex], #1为男性，2为女性(微信标准)
                nick_name:  r[:nickname],
                avatar_url: r[:headimgurl]
            }
            update w_cache: q
            user.update(q) if user.present?
          end
          yield if block_given?
        end

        errback do |debug_doc|
          update fetch_debug: debug_doc
          yield if block_given?
        end

        # http://oqjyh49f5.bkt.clouddn.com/:user_id
      #   if h[:avatar_url].present?
      #     res = Qiniu.fetch_file(
      #         src:    h[:avatar_url],
      #         key:    "csapp20/avatars/#{user_id}",
      #         bucket: 'car-pics'
      #     )
      #     u.inc avatar_ver: 1 if res.success?
      #   end
      #
      #   {
      #       status: 'succ',
      #       debug:  h
      #   }
      # rescue
      #   {
      #       status: 'fail',
      #       debug:  h
      #   }
      end
        
    end

    class Alipay < self

      AlipayUrl = 'https://openapi.alipay.com/gateway.do'

      def comm_doc(addon = {})
        {
          app_id:         '2016101502183655',
          charset:        'utf-8',
          sign_type:      'RSA',
          timestamp:      Time.current.strftime('%F %T'),
          version:        '1.0'
        } + addon
      end

      def fetch_user_info

        if w_cache.present?
          user.update w_cache
          yield if block_given?
          return
        end

        addon = {
          method: 'alipay.user.info.share',
          auth_token: access_token
        }
        doc = comm_doc(addon).compact_blank
        AlipaySignTools.sign!(doc)
        AsyncHttp.form_post(AlipayUrl, body: doc).notify(self)

        callback do |http|
          doc = Json(http.response)
          if doc[:sign]
            sign_result, r = AlipaySignTools.verify(doc)
            if sign_result
              q = {
                  sex:        (r[:gender].downcase == 'f' ? 2 : 1), #1为男性，2为女性(微信标准)
                  nick_name:  r[:nick_name],
                  avatar_url: r[:avatar]
              }
              update w_cache: q
              user.update q
            else
              update fetch_debug: doc.merge(sign_ok: false)
            end
          else
            update fetch_debug: doc
          end
          
          yield if block_given?
        end

        errback do |debug_doc|
          update fetch_debug: debug_doc
          yield if block_given?
        end

      end

    end

  end
end
