require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

# 加载环境变量
env = ENV.fetch('JASON_ENV', 'development')
MyEnv.switch_env(env)

require_rel %w[auto_load]

POOUL2ECP_SFTP = '/home/sftpuser1/pay_orders/'
PAY_ORDERS_DIR = '/js/websites/data/pooul2ecp_bills/'

DETAIL_HEADERS = {
  channel_name:      '支付渠道',
  fundAcc:           '子账簿帐号',
  created_at:        '创建时间',
  trade_at:          '付款完成时间',
  # tally_date:        '记账日期',
  merchant_id:       '商户编号',
  partner_mch_id:    '自定义商户编号',
  short_name:        '商户简称',
  pay_order_id:      '平台订单号',
  mch_trade_id:      '商户订单号',
  # out_trade_id:      '支付渠道单号',
  pay_type:          '支付类型',
  trade_state:       '支付状态',
  total_fee:         '支付金额',
  settle_rate:       '手续费率',
  trade_fee:         '手续费金额',
  # coupon_fee:        '代金券金额',
  settle_fee:        '应结算金额',
  refund_order_id:   '退款单号',
  refund_fee:        '退款金额',
  # coupon_refund_fee: '代金券退款金额',
  refund_status:     '退款状态',
  # appid:             'appid',
  openid:            '付款人信息',
  body:              '商品描述',
  attach:            '附加信息',
  # device_info:       '设备编号',
  # op_user_id:        '操作员',
  bank_type:         '付款渠道',
  # fee_type:          '币种'
}

pm_ids = PlatformMerchant.where('cmbc_config.pooul2ecp' => true).pluck(:_id)
w_date = Date.yesterday
# pm_ids = ['6044885632395970'] # uat
# pm_ids = ['3045045274150026'] # vt
# w_date = '2019-07-23'.to_date

pm_ids.each do |pm_id|
  pm = Merchant.find(pm_id)
  mids = pm.descendant_ids
  qable = PooulDailyBillDetail.in(merchant_id: mids).of_date(w_date)

  next if pm.dig(:cmbc_config, :sign_no).blank?

  base_name = pm.dig(:cmbc_config, :sign_no) + '_' + w_date.to_ymd_str
  fn_d = PAY_ORDERS_DIR + base_name + '.csv'
  FileUtils.rm_rf(fn_d) if File.exist?(fn_d)
  CSV.create_with_bom(fn_d, headers: DETAIL_HEADERS.values) do |csv|
    qable.each do |d|
      m = Merchant.find(d.merchant_id)
      csv << DETAIL_HEADERS.keys.map do |k|
        if k == :channel_name
          v = TradeOrder::CHANNEL_TYPE_DESC[d._type.split('::').last]
        elsif k == :fundAcc
          v = "#{ m.dig(:cmbc_info, :fundAcc) }"
        elsif k == :partner_mch_id
          v = "#{ m.try(:partner_mch_id) }"
        elsif k == :short_name
          v = "#{ m.business[:short_name] }"
        else
          v = _cent_to_yuan(k, d.try(k))
        end
        # 这几个字段会被科学计数法干扰
        # v = '`' + v if k.in?([:fundAcc, :merchant_id, :partner_mch_id, :mch_trade_id, :out_trade_id])
        # 要替换成中文
        v = PayOrder::PAY_TYPE_DESC[v] if k == :pay_type
        v = Response::TRADE_DESC[v.to_i] if k == :trade_state

        v
      end
    end
  end
  # 加密文件
  CmbcUtils.encrypt_file(pm, base_name, w_date)
  dested_name = base_name + '.csv'
  dested = POOUL2ECP_SFTP + w_date.strftime('%Y%m%d') + '/' + dested_name
  # 测试环境需转移文件至指定目录
  if env == 'development'
    url = 'https://md.pooul.com/ecp_tool/pooul2ecp'
    HTTParty.post(url, body: { file: File.open(dested), file_name: dested_name, w_date: w_date.strftime('%Y%m%d') })
  end
  # 发通知
  CmbcUtils.pooul2ecp_notify(pm, dested_name, w_date)
end

# JASON_ENV="development" ruby pooul2ecp.rb
# 05 14 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="development" ruby pooul2ecp.rb'
# JASON_ENV="production" ruby pooul2ecp.rb
# 00 14 * * * /bin/bash -l -c 'cd /js/websites/szpl-master && JASON_ENV="production" ruby pooul2ecp.rb'
