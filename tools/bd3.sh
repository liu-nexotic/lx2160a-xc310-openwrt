#!/bin/sh
rm -f /tmp/board.json /tmp/.board.json.tmp
/bin/board_detect /tmp/board.json
tr -d "\n" < /tmp/board.json
echo
/etc/init.d/rpcd restart; sleep 1
ubus -S call luci getBuiltinEthernetPorts
