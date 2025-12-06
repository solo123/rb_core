# frozen_string_literal: true

module Ns
  class TermReport
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:TermReport) }

    field :sn, type: String
    field :privince, type: String
    field :city, type: String
    field :area, type: String
    field :address, type: String

    field :cusid, type: String
    field :appid, type: String

    belongs_to :merchant

    def add
      url = 'https://vsp.allinpay.com/cusapi/merchantapi/addterm'
      # 找微信的反扫就够了
      q = { merchant_id: merchant_id, pay_type: 'wechat.micro' }
      pr = PayRoute.enabled.where(q).sample
      if pr.nil? && merchant === TenantMerchant # 入驻商户自己没配路由时，使用平台的，否则用自己的
        pr = merchant.internal_pay_routes(q[:pay_type])
      end
      return { ret: false, msg: '该商户没有合适的路由进行报备' } if pr.nil?
      doc = {
        orgid: pr[:sp_mch_id],
        cusid: pr[:channel_mch_id],
        appid: pr[:channel_appid],
        version: '12',
        termno: id_desc,
        devicetype: '11',
        termsn: sn,
        operation: '00', # 00：新增；01：修改；02：注销；（注销时，仅需上送termno字段）
        termstate: '00', # 00：启用；01：注销
        termaddress: "#{ province }-#{ city }-#{ area }-#{ address }",
      }
      doc = pr.sign!(doc)
      resp = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      resp = Json(resp.body)
      if resp[:retcode] == 'SUCCESS'
        update(cusid: pr[:channel_mch_id], appid: pr[:channel_appid])
        { ret: true }
      else
        update(doc: doc, resp: resp)
        { ret: false, msg: resp[:retmsg] }
      end
    end

    def id_desc
      "%08d" % id
    end

    def zt_add
      url = 'https://www.umbpay.com/qrpay/apitrans/service.do'
      route = PayRoute.find(self[:route_id])
      head = {
        platmerid: route[:channel_mch_id],
        tranflow: route[:channel_mch_id] + SecureRandom.hex(10),
        trancode: 'QR1021',
        clienttime: Time.current.strftime('%Y%m%d%H%M%S')
      }
      body_data = {
        merid: route[:channel_mch_id],
        chltype: self[:chltype],
        operationId: '00', # 新增
        deviceId: id_desc, # 递增
        deviceType: '11', # 设备类型
        deviceAddress: self[:address],
        provinceCode: self[:area_code].to_s[0, 2] + '0000',
        cityCode: self[:area_code].to_s[0, 4] + '00',
        districtCode: self[:area_code].to_s[0, 6],
      }
      d = { message: { data: { body: body_data, head: head } } }
      data = route.sign!(d)
      response = HTTParty.post(url, body: data, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      ret = (Json(route.decrypt(response.body)) rescue Json(response.body))
      # log.update(response: resp)
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        self.update(channel_mch_id: route[:channel_mch_id], chltype: self[:chltype])
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
      }
    end

    def ztfz_add
      url = 'https://www.umbpay.cn/cmsmeraccess/trans/service.do'
      route = PayRoute.find(self[:route_id])
      m = route.merchant
      pm = m.tenant_merchant? ? m.platform_merchant : m
      mc = pm.merchant_config
      head = {
        platmerid: mc[:zt_platmerid] || 'CF2000733932',
        tranflow: (mc[:zt_platmerid] || 'CF2000733932') + Date.current.strftime('%Y%m%d') + SecureRandom.hex(6),
        trancode: 'CMS036',
        mertrandate: Time.now.strftime('%Y%m%d'),
        mertrantime: Time.now.strftime('%H%M%S')
      }
      body = {
        merid: route[:channel_mch_id],
        chltype: self[:chltype],
        operationId: '00', # 新增
        deviceId: id_desc, # 递增
        deviceType: '11', # 设备类型
        deviceAddress: self[:address],
        provinceCode: self[:area_code].to_s[0, 2] + '0000',
        cityCode: self[:area_code].to_s[0, 4] + '00',
        districtCode: self[:area_code].to_s[0, 6],
      }.compact_blank!
      d = { body: body, head: head }
      data = { message: { data: { body: body, head: head }, sign: ZtSignUtils.ztfz_sign(d, m) } }
      # log = ZtfzLog.create(request: data)
      doc = {
        formatType: 'json',
        cryptType: 'cert',
        signType: 'cert',
        data: ZtSignUtils.ztfz_encrypt(data)
      }
      response = HTTParty.post(url, body: doc, headers: { 'content-Type' => 'application/x-www-form-urlencoded' })
      ret = Json(ZtSignUtils.ztfz_decrypt(response.body, m))
      # log.update(response: resp)
      # puts ztfz_verify(r[:message][:data], r[:message][:sign])
      if ret[:message][:data][:head][:respcode] == 'C000000000'
        self.update(channel_mch_id: route[:channel_mch_id], chltype: self[:chltype])
      end
      {
        code: (ret[:message][:data][:head][:respcode] == 'C000000000' ? 0 : ret[:message][:data][:head][:respcode]),
        msg: ret[:message][:data][:head][:respmsg],
      }
    end

  end
end
