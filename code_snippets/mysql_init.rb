active_record
def connect_db
  ActiveRecord::Base.establish_connection(
    YAML.load_file("config/database.yml")["development"])
end
def run
  connect_db()
end

ActiveRecord::Base.establish_connection(
  host:     'localhost',
  port:     '3306',
  database: 'ct7',
  username: 'js',
  password: 'jsm',
  adapter:  'mysql2',
  encoding: 'utf8',
  pool:     5,
  timeout:  5000
)


class User < ActiveRecord::Base
end


