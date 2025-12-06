#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

module Ns
  PhoneRegexp    = /\A(1(3|6|7|8|9)[0-9]|14[57]|15[^4])\d{8}\z/
  EmailRegexp    = /\A([^@\s]+)@((?:[-a-z0-9]+\.)+[a-z]{2,})\z/i
  HttpUrlRegexp  = %r{\Ahttps?://}i
  UserNameRegexp = /\A(?![0-9]+$)[0-9A-Za-z]{6,20}\z/
  PasswordRegexp = /\A(?=.*[A-Za-z])(?=.*\d)(?=.*[$@$!%*#?&_.])[A-Za-z\d$@$!%*#?&_.]{8,20}\z/

  HttpJsonHeader = {'Content-Type' => 'application/json; charset=utf-8'}
  HttpFormHeader = {'Content-Type' => 'application/x-www-form-urlencoded; charset=utf-8'}
  HttpXmlHeader  = {'Content-Type' => 'application/xml; charset=utf-8'}

  REQ_CONTENT_TYPE = {
      json: HttpJsonHeader,
      xml:  HttpXmlHeader,
      form: HttpFormHeader
  }

  AppErr = Class.new(RuntimeError) do
    attr_accessor :ex_extra
  end

  ENABLE_DISABLE_PATTERN = Mustermann.new '/:id/enable_disable/:true_false', capture: {true_false: ['true', 'false']}
end
