#!/bin/sh
ip link set lo up 2>/dev/null
echo "B $(cat /sys/class/net/eth3/statistics/tx_bytes) $(cat /sys/class/net/eth3/statistics/rx_bytes) $(cat /sys/class/net/eth0/statistics/tx_bytes) $(cat /sys/class/net/eth0/statistics/rx_bytes)"
sleep 12
echo "A $(cat /sys/class/net/eth3/statistics/tx_bytes) $(cat /sys/class/net/eth3/statistics/rx_bytes) $(cat /sys/class/net/eth0/statistics/tx_bytes) $(cat /sys/class/net/eth0/statistics/rx_bytes)"
