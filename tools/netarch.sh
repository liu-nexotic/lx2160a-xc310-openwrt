#!/bin/sh
# eth0 ???? lan(dhcp)?eth1/2/3 ?? br-mgmt ??+DHCP???
uci set network.@device[0].ports='eth0'
uci -q delete network.@device[1] 2>/dev/null
uci add network device > /dev/null
uci set network.@device[-1].name='br-mgmt'
uci set network.@device[-1].type='bridge'
uci set network.@device[-1].stp='1'
uci add_list network.@device[-1].ports='eth1'
uci add_list network.@device[-1].ports='eth2'
uci add_list network.@device[-1].ports='eth3'
uci set network.mgmt=interface
uci set network.mgmt.device='br-mgmt'
uci set network.mgmt.proto='static'
uci set network.mgmt.ipaddr='192.168.1.1'
uci set network.mgmt.netmask='255.255.255.0'
# DHCP server on mgmt only
uci set dhcp.mgmt=dhcp
uci set dhcp.mgmt.interface='mgmt'
uci set dhcp.mgmt.start='100'
uci set dhcp.mgmt.limit='50'
uci set dhcp.mgmt.leasetime='12h'
# lan ??? mgmt
fw_zone=$(uci -q get firewall.@zone[0].name || echo lan)
uci add_list firewall.@zone[0].network='mgmt'
uci commit
/etc/init.d/network restart
sleep 8
/etc/init.d/dnsmasq restart
echo ===STATE===
ip -br addr show br-lan br-mgmt 2>/dev/null || { ip -br addr show br-lan; ip -br addr show br-mgmt; }
