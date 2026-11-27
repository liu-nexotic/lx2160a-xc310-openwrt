#!/bin/sh
IF=${1:-eth0}
killall pppd 2>/dev/null; sleep 1
ip link set $IF up
USER="${PPPOE_USER:?请设置环境变量 PPPOE_USER}"
PASS="${PPPOE_PASS:?请设置环境变量 PPPOE_PASS}"
pppd plugin /usr/lib/pppd/2.5.4/pppoe.so $IF user "$USER" password "$PASS" \
  noipdefault noauth persist debug logfile /tmp/dial.log >/dev/null 2>&1 &
PID=$!
echo "tcpdump $IF 18s ..."
tcpdump -i $IF -n -e -tt -c 30 2>/dev/null
kill $PID 2>/dev/null; killall pppd 2>/dev/null
echo "=== dial.log tail ==="; tail -8 /tmp/dial.log
