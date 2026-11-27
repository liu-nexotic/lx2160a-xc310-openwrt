#!/bin/sh
sleep 6
ls /sys/class/net/br-lan/brif/
brctl showstp br-lan 2>/dev/null | head -12
ubus -S call network.device status | tr "," "\n" | grep -E "bridge-members|eth[0-9]" | head -6
