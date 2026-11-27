#!/bin/sh
for e in eth0 eth1 eth2 eth3; do
  [ -e /sys/class/net/$e ] && echo "$e carrier=$(cat /sys/class/net/$e/carrier 2>/dev/null) speed=$(cat /sys/class/net/$e/speed 2>/dev/null)"
done
grep -E 'eth0|eth1' /proc/net/dev
