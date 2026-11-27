#!/bin/sh
ubus -S call network.device dump | tr "," "\n" | grep -E "parent|\"eth[0-9]\"|\"type\"" | head -20
echo ===RELOAD===
ubus call network reload 2>&1
sleep 5
ubus -S call network.device status | tr "," "\n" | grep -E "bridge-members" | head -2
