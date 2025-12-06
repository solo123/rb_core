require 'yaml'
begin
  YAML.load_file('config/app_conf.yml')
  puts "YAML Syntax OK"
rescue StandardError => e
  puts "YAML Syntax Error: #{e.message}"
end
