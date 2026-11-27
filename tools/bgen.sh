#!/bin/sh
ls /sbin | grep -i board
grep -rn "board.d" /lib/preinit/* /sbin/boarddetect 2>/dev/null | head -5
echo ===MANUAL-RUN===
rm -f /tmp/board.json; echo "{}" > /tmp/board.json
export BOARDBIN=/tmp
. /lib/functions/uci-defaults.sh
for f in /etc/board.d/*; do sh $f 2>/dev/null; done
tr -d "\n" < /tmp/board.json | head -c 400
echo
/etc/init.d/rpcd restart; sleep 1
ubus -S call luci getBuiltinEthernetPorts
