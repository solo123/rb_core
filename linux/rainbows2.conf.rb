#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

home = '/js/websites/szpl-master2'
working_directory home
pid '/tmp/rainbows2.pid'
stderr_path home + '/log/error.rainbows.log'
stdout_path home + '/log/output.rainbows.log'

# listen 'localhost:7800'
listen '/tmp/rainbows2.sock'
worker_processes 2# assuming four CPU cores
user 'nginx'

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

before_fork do |server, worker|
  old_pid = "#{server.config[:pid]}.oldbin"
  next unless File.exists?(old_pid) && old_pid != server.pid
  sig = (worker.nr + 1) >= server.worker_processes ? :QUIT : :TTOU
  Process.kill(sig, File.read(old_pid).to_i)
rescue Errno::ENOENT, Errno::ESRCH
end


#
# after_worker_ready do |_server, worker|
#   EM.add_periodic_timer(5) { puts Time.to_s } if (worker.nr + 1) >= server.worker_processes
# end


