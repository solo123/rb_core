#!/bin/sh
PATH=/root/.rbenv/shims:/root/.rbenv/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/root/bin
APP_HOME=/js/websites/szpl
cd $APP_HOME
case "$1" in
  start)
	/root/.rbenv/versions/2.3.3/bin/bundle exec rainbows -D -N -c $APP_HOME/linux/rainbows.conf.rb
	;;
  stop)
	kill -QUIT `cat $APP_HOME/tmp/rainbows.pid`
	;;
  restart)
  $0 cls
  kill -USR2 `cat $APP_HOME/tmp/rainbows.pid`
	;;
  reload)
  kill -HUP `cat $APP_HOME/tmp/rainbows.pid`
	;;
  add)
  kill -TTIN `cat $APP_HOME/tmp/rainbows.pid`
  ;;
  sub)
  kill -TTOU `cat $APP_HOME/tmp/rainbows.pid`
  ;;
  relog)
  kill -USR1 `cat $APP_HOME/tmp/rainbows.pid`
  ;;
  cls)
  > $APP_HOME/log/error.rainbows.log
  > $APP_HOME/log/output.rainbows.log
  ;;
  log)
  ps -aux | grep -i rainbows
  cat /js/websites/szpl/log/error.rainbows.log
  ;;
  *)
	echo "Usage: app {start|stop|reload|restart|add|sub|relog|cls|log}" >&2
	exit 3
	;;
esac
exit 0
