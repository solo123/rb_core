require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

CSV.foreach("/js/websites/mage.csv") do |row|
  data = {
    license_type: 1,
    owner: {
      name: row[2],
      idcard_num: row[3],
      mobile: row[4]
    },
    corporate: {
      full_name: row[5],
      license_num: '',
    },
    business: {
      short_name: row[1],
      province: row[6],
      urbn: row[7],
      area: row[8],
      area_code: row[9],
      address: row[10]
    },
    credit_info: {
      business_year: row[11],
      cooperation_time: row[12],
      curr_year_amount: row[13],
      last_year_amount: row[14],
    }
  }
  Merchant.find(row[0]).update(data)
end

# JASON_ENV="development" ruby fix_trade_order.rb
# JASON_ENV="production" ruby fix_trade_order.rb
