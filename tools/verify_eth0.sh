#!/bin/sh
IF=eth0
killall pppd 2>/dev/null; killall accel-pppd 2>/dev/null; sleep 1
ip link set $IF up
echo "carrier=$(cat /sys/class/net/$IF/carrier 2>/dev/null) speed=$(cat /sys/class/net/$IF/speed 2>/dev/null)"
echo "=== passive tcpdump $IF 10s ==="
timeout 10 tcpdump -i $IF -n -e -tt -c 20 2>/dev/null
echo "=== (end) rx: ==="
grep "$IF" /proc/net/dev
