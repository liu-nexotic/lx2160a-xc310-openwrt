#!/bin/sh
echo "=== tools ==="
for t in tcpdump nc ping; do which $t >/dev/null 2>&1 && echo "$t: yes" || echo "$t: no"; done
echo "=== eth0/eth1 link detail ==="
for e in eth0 eth1; do
  [ -e /sys/class/net/$e ] && echo "$e carrier=$(cat /sys/class/net/$e/carrier) speed=$(cat /sys/class/net/$e/speed 2>/dev/null) duplex=$(cat /sys/class/net/$e/duplex 2>/dev/null)"
done
echo "=== /proc/net/dev eth0/eth1 (t0) ==="
grep -E 'eth0|eth1' /proc/net/dev
echo "=== send 3 PADI then watch rx ==="
killall pppd 2>/dev/null; sleep 1
pppd plugin /usr/lib/pppd/2.5.4/pppoe.so eth1 noipdefault noauth persist debug logfile /tmp/d.log >/dev/null 2>&1 &
sleep 6
grep -E 'eth0|eth1' /proc/net/dev
echo "=== any non-pppoe frames? rx counter delta above ==="
killall pppd 2>/dev/null
echo "=== dmesg tail (link events) ==="
dmesg 2>/dev/null | tail -15
