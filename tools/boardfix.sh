#!/bin/sh
cat > /etc/board.d/02_network_xc310 <<EOF
#!/bin/sh
. /lib/functions/uci-defaults.sh

board_config_update
ucidef_set_interface_lan "eth0 eth1 eth2 eth3"
board_config_flush

exit 0
EOF
chmod +x /etc/board.d/02_network_xc310
/sbin/boarddetect -q 2>/dev/null || boarddetect -q 2>/dev/null || /sbin/detect 2>/dev/null
cat /tmp/board.json 2>/dev/null | tr -d "\n" | head -c 300
echo
/etc/init.d/rpcd restart
sleep 2
ubus -S call luci getBuiltinEthernetPorts
