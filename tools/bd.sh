#!/bin/sh
/bin/board_detect /tmp/board.json
tr -d "\n" < /tmp/board.json | head -c 400
echo
/etc/init.d/rpcd restart; sleep 1
ubus -S call luci getBuiltinEthernetPorts
