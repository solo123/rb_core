require 'bundler/setup'
Bundler.require :default

require_rel %w[config refine lib model2 helper]

require_relative 'app_base'
require_rel 'url_router'

require 'raven'
Raven.configure do |config|
  config.server = 'https://04d34e970fe44de98581dc4092602c16@sentry.yingxuan.io/9'
end
use Raven::Rack

map_run!
#
# ::Mongoid::Tasks::Database.remove_undefined_indexes
# ::Mongoid::Tasks::Database.create_indexes

