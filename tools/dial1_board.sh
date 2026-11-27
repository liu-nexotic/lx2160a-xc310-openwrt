#!/bin/sh
# single PPPoE dial on eth1 (ONU) to validate path
killall accel-pppd 2>/dev/null
/etc/init.d/accel-ppp stop 2>/dev/null
sleep 1
killall pppd 2>/dev/null
sleep 1
ip link set eth1 up
: > /tmp/dial1.log
USER="${PPPOE_USER:?请设置环境变量 PPPOE_USER}"
PASS="${PPPOE_PASS:?请设置环境变量 PPPOE_PASS}"
setsid pppd plugin pppoe.so eth1 user "$USER" password "$PASS" \
  noipdefault noauth nodetach persist debug \
  >/tmp/dial1.log 2>&1 &
echo "waiting 25s..."
sleep 25
echo "=== ppp addr ==="
ip -br addr show 2>/dev/null | grep -i ppp
echo "=== log tail ==="
tail -25 /tmp/dial1.log
