#!/bin/sh
IF=${1:-eth0}
killall accel-pppd 2>/dev/null; killall pppd 2>/dev/null; sleep 1
ip link set $IF up
: > /tmp/dial.log
USER="${PPPOE_USER:?请设置环境变量 PPPOE_USER}"
PASS="${PPPOE_PASS:?请设置环境变量 PPPOE_PASS}"
pppd plugin /usr/lib/pppd/2.5.4/pppoe.so $IF user "$USER" password "$PASS" \
  noipdefault noauth persist debug logfile /tmp/dial.log >/tmp/dial.out 2>&1 &
PID=$!
echo "dialing on $IF (pid=$PID), wait 25s..."
sleep 25
echo "=== ppp addr ==="; ip -br addr show | grep -i ppp
echo "=== $IF rx ==="; grep "$IF" /proc/net/dev
echo "=== dial.log ==="; tail -30 /tmp/dial.log
echo "=== dial.out ==="; cat /tmp/dial.out
kill $PID 2>/dev/null
