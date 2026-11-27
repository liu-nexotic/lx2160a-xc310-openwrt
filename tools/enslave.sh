#!/bin/sh
ip link set eth1 up
ip link set eth2 up
ip link set eth3 up
ip link set eth1 master br-lan
ip link set eth2 master br-lan
ip link set eth3 master br-lan
sleep 4
echo BRIF: $(ls /sys/class/net/br-lan/brif/ | tr "\n" " ")
ubus -S call network.device status > /tmp/ds.json
grep -o "bridge-members\":\[[^]]*\]" /tmp/ds.json
