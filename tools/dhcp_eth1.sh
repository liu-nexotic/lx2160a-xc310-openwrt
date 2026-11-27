#!/bin/sh
killall pppd 2>/dev/null; killall accel-pppd 2>/dev/null; sleep 1
echo "=== tcpdump eth1 (10s) while trying DHCP ==="
( timeout 12 tcpdump -i eth1 -n -e -c 10 2>/dev/null ) &
TCPID=$!
echo "=== udhcpc eth1 ==="
udhcpc -i eth1 -t 5 -T 3 -b -s /tmp/udhcpc.script 2>&1 | head -20
sleep 2
kill $TCPID 2>/dev/null; wait 2>/dev/null
echo "=== eth1 addr after ==="
ip -br addr show eth1
echo "=== /proc/net/dev eth1 ==="
grep eth1 /proc/net/dev
killall udhcpc 2>/dev/null
