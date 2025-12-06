#Author: Jason.liu, Contact: jminfo@126.com
require 'bundler/setup'
Bundler.require :default#, :debug

require_rel %w[config refine lib model2]
include Ns

def create_indexes
  ::Mongoid::Tasks::Database.create_indexes
end

def remove_undefined_indexes
  ::Mongoid::Tasks::Database.remove_undefined_indexes
end

def remove_indexes
  ::Mongoid::Tasks::Database.remove_indexes
end

def refresh_indexes
  remove_indexes
  create_indexes
end

def refresh_indexes2
  remove_undefined_indexes
  create_indexes
end

def show_index(k)
  Constget(k).collection.indexes.each {|d| p d} && nil
end

def all_index
  Merchant.mongo_client.database.collections.sort_by(&:name).each do |c|
    puts "\n", c.name
    c.indexes.each {|e| p e.except('v', 'ns', 'background', 'name') unless e['name'] == '_id_'}
  end
  nil
end

# run from prod env
# def copy_err_msg
#   if production_env?
#     t = ErrMsg.with(client: 'njfz_devel').all.map &:as_document
#     ErrMsg.delete_all
#     ErrMsg.create t
#   end
#   if development_env?
#     t = ErrMsg.all.map &:as_document
#     c = ErrMsg.with(client: 'njfz_prod')
#     c.delete_all
#     c.create t
#   end
#
# end

def aplog(model = ErrLog, id)
  ap model.find(id)
end

def drop_dups(model, *keys)
  uniqs = Set[]
  model.each do |d|
    t = d.as_document.values_at(*keys)
    uniqs.include?(t) ? d.destroy : uniqs << t
  end
end

def geths
  {a: 1, b:'abc', c: {d: [1,2,3], 'e' => 'abc'}, f: ['a','b'], 'g' => true}
end

def cls_test
  [
    AsyncTrace, Debug, ErrLog,
    User::CustomerUser, User::PooulUser, Merchant, SnsAccount,
    Job, TmpToken, QiniuNotify,
    MerchantUserBinding, BindingCode,
    BankCard
  ].each { |db| db.delete_all }
end

def mg_copy(table_name)
  k = Ns.Constget(table_name)
  MyEnv.switch_env :development
  arr = k.all.to_a
  MyEnv.switch_env :production
  arr.each { |d| k.create d.as_document }
end
