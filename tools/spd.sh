#!/bin/sh
for e in eth0 eth1 eth2 eth3; do
  c=$(cat /sys/class/net/$e/carrier 2>/dev/null)
  s=$(cat /sys/class/net/$e/speed 2>/dev/null)
  echo "$e carrier=$c speed=${s}Mb/s"
done
dmesg | grep -a "Link Event" | grep -aE "dpni.(1|0)" | tail -4
