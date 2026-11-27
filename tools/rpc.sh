#!/bin/sh
ubus -S list | grep -a luci
echo ===TRY1===
ubus -S call luci-internal.network getSwitchDevices 2>&1 | head -c 300
echo
echo ===TRY2===
ubus -S call luci-rpc getSwitchDevices 2>&1 | head -c 300
