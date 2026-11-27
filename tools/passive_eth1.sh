#!/bin/sh
killall pppd 2>/dev/null; killall udhcpc 2>/dev/null; sleep 1
echo "eth1 rx_before: $(grep eth1 /proc/net/dev)"
echo "=== passive tcpdump eth1 15s (capture anything from ONU) ==="
timeout 15 tcpdump -i eth1 -n -e -c 20 -tt 2>/dev/null
echo "eth1 rx_after : $(grep eth1 /proc/net/dev)"
