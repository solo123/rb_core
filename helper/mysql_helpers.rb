# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

module Ns
  module MysqlHelpers
    CONF = YAML.load_file('config/mysql.yml')
    Mysql2::Client.default_query_options.merge!(
      symbolize_keys: true,
      cache_rows:     false,
      stream:         false
    )

    def mysql
      unless $dms_client&.ping
        $dms_client = Mysql2::Client.new(CONF)
      end
      $dms_client
    end
  end
end
