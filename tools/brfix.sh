#!/bin/sh
uci add_list network.@device[0].ports=eth2
uci add_list network.@device[0].ports=eth3
uci -q delete network.test2
uci -q delete network.test3
uci set network.@device[0].stp='1'
uci set network.@device[0].ageing_time='30'
uci commit network
uci show network.@device[0] | head -8
/etc/init.d/network restart
