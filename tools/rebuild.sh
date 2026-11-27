#!/bin/sh
ip link set eth2 nomaster 2>/dev/null
ip link set eth3 nomaster 2>/dev/null
echo dpni.1 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind
echo dpni.0 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind
sleep 1
echo dpni.1 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/bind
echo dpni.0 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/bind
sleep 2
uci set network.lan.defer='1'
uci commit network
/etc/init.d/network restart
sleep 8
echo ===BRIF===
ls /sys/class/net/br-lan/brif/
echo ===NETIFD===
ubus -S call network.device status | tr ",{" "\n\n" | grep -oE "\"eth[0-9]\"" | sort -u
