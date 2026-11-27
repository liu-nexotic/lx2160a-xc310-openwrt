#!/bin/sh
# one-shot: apply 4-port lan config to running board
PC=192.168.120.104
wget -q -O /etc/board.d/02_network_xc310 http://$PC:8888/02_network_xc310 && chmod +x /etc/board.d/02_network_xc310
wget -q -O /usr/sbin/xc6proxy.sh http://$PC:8888/xc6proxy.sh
uci -q batch <<EOT
set network.lan.device='br-lan'
del_list network.@device[0].ports='eth0'
add_list network.@device[0].ports='eth1'
add_list network.@device[0].ports='eth2'
add_list network.@device[0].ports='eth3'
EOT
uci -q commit network
boarddetect -b -q > /etc/board.json
/etc/init.d/network reload
sleep 6
/usr/sbin/xc6proxy.sh
ip -br addr show br-lan
echo SETUP4_DONE
