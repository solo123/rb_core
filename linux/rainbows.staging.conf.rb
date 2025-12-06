#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

home = '/app'
working_directory home
pid '/tmp/rainbows.prod.pid'

listen 7800
# listen '/tmp/rainbows.prod.sock'
worker_processes 2 # assuming four CPU cores
# user 'nginx'

Rainbows! do
  use :EventMachine # concurrency model to use
  worker_connections 50
  keepalive_timeout 65
  keepalive_requests 500
  # client_header_buffer_size 2 * 1024 # 2 kilobytes
  # client_max_body_size 5*1024*1024 # 5 megabytes
end

check_client_connection false
preload_app true
rewindable_input false