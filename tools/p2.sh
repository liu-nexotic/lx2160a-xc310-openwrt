#!/bin/sh
ubus -S call network.device status | tr "," "\n" | grep -E "bridge-members|eth[0-9]" | head -8
echo ===LUCI_RPC===
ubus -S call luci-rpc getSwitchDevices 2>/dev/null | head -c 400
echo
ubus -S call luci-rpc-ucode getSwitchDevices 2>/dev/null | head -c 400
