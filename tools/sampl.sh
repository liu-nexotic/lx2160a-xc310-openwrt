#!/bin/sh
ip netns exec n2 iperf3 -s -B 10.99.1.2 -p 6100 -D --one-off
sleep 1
ip netns exec n1 iperf3 -c 10.99.1.2 -p 6100 -u -b 0 -l 1400 -t 12 -P 8 >/dev/null 2>&1 &
sleep 4
A=$(ip netns exec n1 ethtool -S eth2 | awk "/tx dequeued bytes/{print \$5}")
TA=$(cut -d. -f1 /proc/uptime)
sleep 5
B=$(ip netns exec n1 ethtool -S eth2 | awk "/tx dequeued bytes/{print \$5}")
TB=$(cut -d. -f1 /proc/uptime)
DT=$((TB-TA)); RT=$(( (B-A)*8/DT/1000000 ))
echo "HW_TX_window_Mbps=$RT"
wait
echo SAMPLE_DONE
