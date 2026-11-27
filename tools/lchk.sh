#!/bin/sh
ubus call network.device status | jsonfilter -e "@[\"br-lan\"].{type,members}" 2>/dev/null
echo ===ETH_STATE===
for e in eth0 eth1 eth2 eth3; do printf "%s operstate=%s carrier=%s\n" $e $(cat /sys/class/net/$e/operstate) $(cat /sys/class/net/$e/carrier 2>/dev/null); done
echo ===LUCI_DUMP===
ubus call luci-rpc getHardware 2>/dev/null | head -c 100; echo
opkg list 2>/dev/null | grep -c luci
