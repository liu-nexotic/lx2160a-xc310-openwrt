#!/bin/sh
for e in eth1 eth2 eth3; do
  uci -q delete network.$e
  uci set network.$e=device
  uci set network.$e.name=$e
  uci set network.$e.type=generic
  uci set network.$e.ignore_carrier=1
  uci add_list network.@device[0].ports=$e 2>/dev/null || true
done
uci commit network
grep -B1 -A3 ignore_carrier /etc/config/network | head -20
/etc/init.d/network restart
