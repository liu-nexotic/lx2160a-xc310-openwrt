#!/bin/sh
ubus -S call network.device status | head -c 1200
echo
echo ===IFACES===
ubus -S call network.interface dump 2>/dev/null | head -c 600
