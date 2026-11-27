#!/bin/sh
# try VLAN-tagged PPPoE PADI on a set of candidate VLANs
IF=${1:-eth0}
USER="${PPPOE_USER:?请设置环境变量 PPPOE_USER}"
PASS="${PPPOE_PASS:?请设置环境变量 PPPOE_PASS}"
VLANS="0 2 3 7 8 9 10 20 41 100 200 835 1000 3961"
killall pppd 2>/dev/null; sleep 1
ip link set $IF up
for v in $VLANS; do
  if [ "$v" = "0" ]; then
    DEV=$IF
  else
    ip link del $IF.$v 2>/dev/null
    ip link add link $IF name $IF.$v type vlan id $v 2>/dev/null || { echo "vlan $v create FAIL"; continue; }
    DEV=$IF.$v
  fi
  ip link set $DEV up
  : > /tmp/dial.$v.log
  pppd plugin /usr/lib/pppd/2.5.4/pppoe.so $DEV user $USER password $PASS \
    noipdefault noauth debug logfile /tmp/dial.$v.log >/dev/null 2>&1 &
  PID=$!
  sleep 10
  kill $PID 2>/dev/null; killall pppd 2>/dev/null; sleep 1
  if grep -qaiE "PADO|PADS|Session ID|authentication" /tmp/dial.$v.log; then
    echo "VLAN $v : *** GOT RESPONSE ***"
    grep -aiE "PADO|PADS|Session|auth" /tmp/dial.$v.log | head -4
  else
    echo "VLAN $v : no response"
  fi
  [ "$v" != "0" ] && ip link del $IF.$v 2>/dev/null
done
echo done
