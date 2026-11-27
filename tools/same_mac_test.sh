#!/bin/sh
IF=eth0
USER="${PPPOE_USER:?请设置环境变量 PPPOE_USER}"
PASS="${PPPOE_PASS:?请设置环境变量 PPPOE_PASS}"
PLG=/usr/lib/pppd/2.5.4/pppoe.so
N=${1:-4}
killall pppd 2>/dev/null; sleep 1
ip link set $IF up
i=1
while [ $i -le $N ]; do
  : > /tmp/m$i.log
  pppd plugin $PLG $IF user $USER password $PASS noipdefault noauth persist debug logfile /tmp/m$i.log >/dev/null 2>&1 &
  i=$((i+1))
done
sleep 20
echo "=== ppp ifaces ==="
ip -br addr show 2>/dev/null | grep -i ppp
echo "=== count ==="
ip -o link show up 2>/dev/null | awk -F': ' '{print $2}' | grep -c '^ppp'
i=1
while [ $i -le $N ]; do
  echo "-- m$i --"
  grep -aE "PADO|PADS|session is|authentication succeeded|SUCCESS|Authentication failed|error" /tmp/m$i.log 2>/dev/null | head -3
  i=$((i+1))
done
killall pppd 2>/dev/null
