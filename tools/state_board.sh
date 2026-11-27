#!/bin/sh
echo "=== BOARD NET STATE ==="
for e in eth0 eth1 eth2 eth3; do
  [ -e /sys/class/net/$e ] && echo "$e carrier=$(cat /sys/class/net/$e/carrier 2>/dev/null) oper=$(cat /sys/class/net/$e/operstate 2>/dev/null) mac=$(cat /sys/class/net/$e/address 2>/dev/null)"
done
echo "--- addrs ---"
ip -br addr show 2>/dev/null | grep -E 'eth|ppp|br-'
echo "--- pppd present? ---"
which pppd; ls /usr/lib/pppd/*/rp-pppoe.so 2>/dev/null || ls /usr/lib/pppd/*.so 2>/dev/null | grep -i pppoe
echo "--- macvlan module? ---"
ls /sys/module/ | grep -i macvlan || echo "no macvlan"
