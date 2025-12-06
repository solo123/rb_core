module Ns # Author: Jason.liu Contact: jminfo@126.com
  class ErrMsg
    include Mongoid::MyDbTools
    include Mongoid::Timestamps

    field :_id, type: String
    field :code, type: Integer, default: -> { AutoIncId.get_next(:ErrMsg) }
    field :msg, type: String, default: ''
    # store_in database: 'app_sys_db'
    # default_scope { asc(:code) }

    #@param hash: {code:***, msg:**}
    def self.set(_id, hash)
      self.where(_id: _id).find_one_and_update({'$set' => hash}, upsert: true, :return_document => :after)
    end

    def self.get(err_msg_id)
      err_msg_id = err_msg_id.to_s
      # msg_key_name = :msg_cn
      # r = if MyEnv.production?
      #       JS_APP[:err_msg] ||= ErrMsg.asc(:code).each_with_object({}) { |d, h| h[d.id] = d.slice(:code, :msg) }
      #       JS_APP[:err_msg][err_msg_id] ||= find_or_create_by(id: err_msg_id).slice(:code, :msg)
      #     else
      #       find_or_create_by(_id: err_msg_id).slice(:code, :msg)
      #     end
      JS_APP[:err_msg] ||= ErrMsg.asc(:code).each_with_object({}) { |d, h| h[d.id] = d.slice(:code, :msg) }
      JS_APP[:err_msg][err_msg_id] ||= find_or_create_by(id: err_msg_id).slice(:code, :msg)
      r = JS_APP[:err_msg][err_msg_id]

      {code: r[:code], msg: r[:msg].presence || err_msg_id}
    end

    def self.get_from_yml(err_msg_id, err_params = {})
      err_msg_id = err_msg_id.to_s
      JS_APP[:yml_err_msg] ||= YAML.load_file('config/err_msg.yml')
      r = JS_APP[:yml_err_msg][err_msg_id]
      if r
        msg = r['msg'].presence || err_msg_id
        msg = msg % err_params if err_params.present?
        { code: r['code'], msg: msg }
      else
        find_or_create_by(id: err_msg_id)
        { code: -1, msg: err_msg_id }
      end
    end

  end
end
