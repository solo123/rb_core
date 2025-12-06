#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  # 渠道编码	渠道名称
  # SWIFT	威富通MD5
  # SWIFTR	威富通RSA
  # CITIC_ALI	支付宝直连
  # CITIC_WECHAT	微信直连
  # UNIPAY	银联分期（乐百分）

  class PayRoute
    include Mongoid::MyDbTools
    include Mongoid::Timestamps
    include Mongoid::MyDisabled

    field :_id, type: Integer, default: -> { AutoIncId.get_next(:PayRoute) }
    # field :channel_name, type: String
    field :pay_type, type: Array, default: []
    
    field :channel_mch_id, type: String #在通道开户获得的商户号
    field :channel_key, type: String #在通道开户获得的key
    field :sp_appid, type: String
    field :sp_key, type: String
    field :sp_mch_id, type: String
    
    belongs_to :merchant
    
    has_many :pay_orders
    has_many :settlements
    # has_many :accounts
    has_many :pay_notifies #, class_name: 'PayNotify' #+ self.class.name.demodulize
    # has_many :pay_responses
    # has_many :invalid_notifies
    # belongs_to :channel, index: true, counter_cache: true

    index merchant_id: 1, pay_type: 1, disabled_at: 1
    
    def self.const_missing(klass)
      const_set klass, Class.new(self) # 动态生成一个新的的的子类
    end

    def _forward(order, act)
      puts "doc for swiftr is #{order},act is #{act}"
      doc = order.send("doc_for_#{act}").compact_blank!.sign_by!(self)
      puts "doc POINT 2"
      doc, ct = case post_content_type[act]
                  when :json, nil
                    [Json(doc), :json]
                  when :xml
                    [doc.to_simple_xml, :xml]
                  else
                    [doc, :form]
                end


      url = order.url_for(act)
      #puts "doc here  is #{doc}"

      if act == :refund && order.pay_order.pay_type_wechat?
        conn_opts = {
            ssl: {
                # :private_key_file => '/Users/dominic/Documents/szpl/config/apiclient_key.pem',
                # :cert_chain_file => '/Users/dominic/Documents/szpl/config/apiclient_cert.pem',
                # :verify_peer => false
                :private_key_file => '/js/websites/szpl/cert/apiclient_key.pem',
                :cert_chain_file => '/js/websites/szpl/cert/apiclient_cert.pem',
                :verify_peer => false
            }
        }
      end
      #puts "doc is #{doc}"
      AsyncHttp.post(url, body: doc, head: REQ_CONTENT_TYPE[ct], conn_opts: conn_opts).notify(self)
    end

    def tran_doc
      TranDoc.Constget(self.short_class_name)
    end

    def pay(pay_order)
      _forward(pay_order, __method__)

      k = PayResponse.Constget(short_class_name)
      on_fail do |debug_doc|
        pay_order.create_pay_response({debug: debug_doc}, k)
        receivers.notify(:http_error, debug: debug_doc)
      end

      on_succeed do |http|
        #puts "http is #{http.response}"
        resp_doc = validated_resp_doc(http.response, __method__)
        #puts "resp doc is #{resp_doc}"
        if resp_doc.nil?
          receivers.notify :resp_validate_err
          next
        end

        # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
        # r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id
        r = pay_order.create_pay_response({orig_doc: resp_doc}, k)
        receivers.notify tran_doc.resp_translate(r)
      end
    end

    def query(pay_order)

      if !pay_order.trade_state.in?([-1, 6]) && pay_order.data.present?

        receivers.notify(code: 0, data: pay_order.data)
        #return
      end

      _forward(pay_order, __method__)

      on_fail do |debug_doc|
        pay_order.pay_queries.create debug: debug_doc
        receivers.notify('http_error', debug: debug_doc)
      end

      on_succeed do |http|
        resp_doc = validated_resp_doc(http.response, __method__)
        if resp_doc.nil?
          receivers.notify 'resp_validate_err'
          next
        end
        r = pay_order.pay_queries.create({orig_doc: resp_doc}, PayQuery.Constget(self.short_class_name))
        # k = resp_doc[:status] == '0' && resp_doc[:result_code] == '0' ? 'success' : 'error'
        receivers.notify(tran_doc.resp_translate(r))
      end
    end

    def refund(refund_order)
      _forward(refund_order, __method__)

      on_fail do |debug_doc|
        #pay_order.create_pay_response(debug: debug_doc)
        receivers.notify('http_error', debug: debug_doc)
      end

      on_succeed do |http|
        resp_doc = validated_resp_doc(http.response, __method__)
        if resp_doc.nil?
          receivers.notify 'resp_validate_err'
          next
        end
        # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
        #r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id
        receivers.notify refund_order.pay_order.translate_refund_doc(resp_doc, refund_order)
      end
    end


    def refund_query(refund_order)

      if (refund_order.status == 0 || refund_order.status == -1)
        receivers.notify(code: 0, data: refund_order.pay_order.translate_refund_local_resp(refund_order))
        #return
      end

      _forward(refund_order, __method__)

      on_fail do |debug_doc|
        #pay_order.create_pay_response(debug: debug_doc)
        receivers.notify('http_error', debug: debug_doc)
      end

      on_succeed do |http|

        resp_doc = validated_resp_doc(http.response, __method__)
        if resp_doc.nil?
          receivers.notify 'resp_validate_err'
          next
        end
        # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
        #r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id
        receivers.notify refund_order.pay_order.translate_refund_query_doc(resp_doc, refund_order)
      end
    end

    def close(pay_order)
      if (pay_order.trade_state == 3)
        receivers.notify(code: 600, msg: "order_already_closed", data: pay_order.data)
        #return
      end
      _forward(pay_order, __method__)

      on_fail do |debug_doc|
        #pay_order.create_pay_response(debug: debug_doc)
        receivers.notify('http_error', debug: debug_doc)
      end

      on_succeed do |http|
        resp_doc = validated_resp_doc(http.response, __method__)
        if resp_doc.nil?
          receivers.notify 'resp_validate_err'
          next
        end
        # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
        #r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id
        receivers.notify pay_order.translate_close_doc(resp_doc)
      end
    end

    def post_content_type
      Hash.new(:json)
    end

    alias resp_content_type post_content_type

    def validated_resp_doc(resp_body, act)

      #puts 'aa', resp_body, 'bb', '|||', act, '--', resp_content_type[act], 'gg'
      #puts "resp_body is #{resp_body}"
      doc = case resp_content_type[act]
              when :json, nil
                Json(resp_body)
              when :xml
                Hash.from_simple_xml(resp_body)
              when :qstr
                Hash.from_qstr(resp_body)
              when :hash
                resp_body
            end
      resp_sign_ok?(doc) ? doc : nil
    end

    def resp_sign_ok?(doc)
      #puts "doc from sb is #{doc[sign_key_name]&.upcase}, our sig is #{signature(doc)}"
      doc[sign_key_name]&.upcase == signature(doc)
    end

    def sign!(doc)
      doc[:nonce_str] = nonce_str

      doc.merge! sign_key_name => signature(doc)
    end

    def sign_key_name
      :sign
    end

    def signature(doc)
      #upcase!
      digest_md5(doc.to_signing_str + "&key=#{share_key}")
    end

    def notify_ack
      'SUCCESS'
    end

    def share_key
      # '5d4b801c0f226edfe1a325d0'
      channel_key
    end


    def sms(pay_order)
      _forward(pay_order, __method__)

      on_fail do |debug_doc|
        #puts "failed"
        receivers.notify('http_error', debug: debug_doc)
      end

      on_succeed do |http|
        resp_doc = validated_resp_doc(http.response, __method__)
        #puts "resp doc is #{resp_doc}"
        if resp_doc.nil?
          receivers.notify 'resp_validate_err'
          next
        end

        # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
        receivers.notify tran_doc.sms_translate(resp_doc)
      end
    end


    def preorder(pay_order)
      receivers.notify(code: 0, data: {da: 123})
    end


    def confirm(pay_order)
      _forward(pay_order, __method__)

      on_fail do |debug_doc|
        puts "failed"
        receivers.notify('http_error', debug: debug_doc)
      end

      on_succeed do |http|
        resp_doc = validated_resp_doc(http.response, __method__)
        #puts "resp doc is #{resp_doc}"
        if resp_doc.nil?
          receivers.notify 'resp_validate_err'
          next
        end

        # r = pay_order.create_pay_response({orig_doc: resp_doc}, PayResponse.Constget(self.short_class_name))
        r = PayResponse.Constget(self.short_class_name).create orig_doc: resp_doc, pay_order_id: pay_order.id
        receivers.notify tran_doc.resp_translate(r)
      end
    end



  end

end


