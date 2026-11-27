#!/bin/sh
killall accel-pppd 2>/dev/null; killall pppd 2>/dev/null; sleep 1
ip link set eth1 up
PLG=/usr/lib/pppd/2.5.4/pppoe.so
ls -l $PLG
: > /tmp/dial1.log
USER="${PPPOE_USER:?请设置环境变量 PPPOE_USER}"
PASS="${PPPOE_PASS:?请设置环境变量 PPPOE_PASS}"
pppd plugin $PLG eth1 user "$USER" password "$PASS" \
  noipdefault noauth persist debug logfile /tmp/dial1.log \
  >/tmp/dial1.out 2>&1 &
PID=$!
echo "started pid=$PID"
sleep 22
echo "=== ps ==="
ps 2>/dev/null | grep -i pppd
echo "=== ppp addr ==="
ip -br addr show | grep -i ppp
echo "=== dial1.out (stderr) ==="
cat /tmp/dial1.out
echo "=== dial1.log ==="
cat /tmp/dial1.log
kill $PID 2>/dev/null
