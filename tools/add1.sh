#!/bin/sh
uci add_list network.@device[0].ports=eth1
uci commit network
echo ---
cat /etc/config/network | sed -n "/config device/,/^$/p"
/etc/init.d/network restart
