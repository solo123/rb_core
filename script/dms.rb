
module Ns
  module DmsHelpers
    def mysql
      unless $dms_client&.ping
        $dms_client = Mysql2::Client.new(
            host: '52.80.117.17',
            port: 23336,
            username: 'MBY_order_UAT',
            password: 'IjcWl_BRgVSJ2',
            database: 'dmssit'
        )
      end
      $dms_client
    end
    
    def pull_status_from_dms
      k = :last_smo_id
      last_smo_id = AutoIncId.get_next(k)
      mysql.query('SELECT * FROM tt_send_mby_order WHERE smo_id > %s ORDER BY smo_id' % last_smo_id, symbolize_keys: true).each do |d|
        case d[:order_status]
        when '1001'
          do_create_settlement(d)
        when '1002'
          s = Settlement.find(d[:_id])
          delete_settlement(s.id, s[:precheck_id])
        when '1003'
          s = Settlement.find(d[:_id])
          put_handover_status(s[:precheck_id])
        end
        AutoIncId.set_start k => d[:smo_id]
      end
      nil
    end
    
    LIST = %i[
      is_complete is_cancel order_status mby_is_sync balance_id
      smo_id smo_instruct_id smo_labour_id smo_part_id
      balance_labour_id io_id smo_labour_id smo_instruct_id
      RECORD_VERSION CREATED_BY CREATED_AT UPDATED_BY UPDATED_AT
      ORGANIZATION_ID DEALER_CODE
    ]
    
    def do_create_settlement(d)
      a = d.except(*LIST).compact   #主文档
      a[:details] = mysql.query('SELECT * FROM tt_send_mby_order_instruct WHERE balance_id = %s' % d[:_id], symbolize_keys: true).map do |d2|
        a2 = d2.except(*LIST).compact
        a2[:parts] = []
        a2[:labours] = mysql.query('SELECT * FROM tt_send_mby_order_labours WHERE io_id = %s' % d2[:id], symbolize_keys: true).map do |d3|
          mysql.query('SELECT * FROM tt_send_mby_order_part WHERE labor_id = %s' % d3[:id], symbolize_keys: true).each do |d4|
            a2[:parts] << d4.except(*LIST).compact
          end
          d3.except(*LIST).compact
        end
        a2
      end
      post_settlements(a)
    end
    
    def post_settlements(t) # t = 用友的数据组装
      # r = curr_user.bookings.create t.merge(dealer_id: curr_user[:dealer_id])
      #
      pre = Precheck.where(id: t[:precheck_id]).first
      
      if pre
        t.merge!(brand_id: pre[:brand_id])
        
        if pre[:device_code]
          Device.where(dealer_id: pre[:dealer_id], code: pre[:device_code]).update(binded_by: nil)
        end
      end
      s = Settlement.create t
      if pre
        ts = Time.current
        q = {settlement_id: s.id, settled_at: ts}
        pre[:out_factory_time] or q[:out_factory_time] = ts
        pre[:out_station_time] or q[:out_station_time] = ts
        pre.update q
      end
      
      OcrPlate.where(s.slice :dealer_id, :vehicle_id).where(settlement_id: nil).update_all settlement_id: s.id
    end

# ?precheck_id=****
# 反结算。
    def delete_settlement(settlement_id, precheck_id = nil)
      # 把结算单的状态改为失效 需要把prechecks表上的settlement_id清空
      Settlement.soft_delete(settlement_id)
      Precheck.find(precheck_id).unset :settlement_id if precheck_id
      # halt_ok
    end

#   交车状态通知(一次)
    def put_handover_status(precheck_id)
      dis = Dispatching.find_by(precheck_id: precheck_id, old_id: nil).tap {|e| e.update handovered: true }
      pre = Precheck.find(precheck_id) rescue halt_ok
      pre.update handovered: true, handovered_at: Time.current
      
      if pre[:device_code]
        Device.where(dealer_id: pre[:dealer_id], code: pre[:device_code]).update(binded_by: nil)
      end
      
      Report.vehicle_handover(pre)
      
      #估价数：检出数
      # ReportbyDav.gjs_tj(Vhc.find(pre[:vhc_id]), pre) if pre[:vhc_id].present?
      #
      # ReportbySa.jcs_tj(pre) # 交车数
      #
      ReportbyDm.gstj(dis) #工时统计
      pre.ocr_plate&.update(handovered: true)
      # halt_ok
    end
  end
end
