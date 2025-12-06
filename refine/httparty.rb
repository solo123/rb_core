if defined? HTTParty
  HTTParty::ConnectionAdapter::OPTION_DEFAULTS.merge!(
    verify:      false,
    verify_peer: false,
    timeout:     10 #超时的秒数，抛异常Net::OpenTimeout: execution expired
  )
end
# Net::OpenTimeout: execution expired
# HTTParty::ConnectionAdapter::OPTION_DEFAULTS[:verify_peer] = false

__END__
:timeout: timeout in seconds

:open_timeout: http connection open_timeout in seconds, overrides timeout if set

:read_timeout: http connection read_timeout in seconds, overrides timeout if set

:debug_output: see HTTParty::ClassMethods.debug_output.

:pem: contains pem data. see HTTParty::ClassMethods.pem.

:verify: verify the server’s certificate against the ca certificate.

:verify_peer: set to false to turn off server verification but still send client certificate

:ssl_ca_file: see HTTParty::ClassMethods.ssl_ca_file.

:ssl_ca_path: see HTTParty::ClassMethods.ssl_ca_path.

:connection_adapter_options: contains the hash you passed to HTTParty.connection_adapter when you configured your connection adapter
