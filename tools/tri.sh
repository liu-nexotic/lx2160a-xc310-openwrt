#!/bin/sh
for port in 6201 6202 6203; do ip netns exec n2 iperf3 -s -B 10.99.1.2 -p $port -D --one-off >/dev/null 2>&1; done
sleep 1
for port in 6201 6202 6203; do
  ip netns exec n1 iperf3 -c 10.99.1.2 -p $port -u -b 0 -l 1400 -t 15 -P 8 >/dev/null 2>&1 &
done
sleep 6
A=$(ip netns exec n1 ethtool -S eth2 | awk "/tx dequeued bytes/{print \$5}")
TA=$(cut -d. -f1 /proc/uptime)
sleep 6
B=$(ip netns exec n1 ethtool -S eth2 | awk "/tx dequeued bytes/{print \$5}")
TB=$(cut -d. -f1 /proc/uptime)
DT=$((TB-TA)); RT=$(( (B-A)*8/DT/1000000 ))
RXA=$(ip netns exec n2 ethtool -S eth3 | awk "/rx frames ok/{print \$4}")
echo "HW_TX_Mbps=$RT"
wait
RB=$(ip netns exec n2 ethtool -S eth3 | awk "/rx frames ok/{print \$4}")
echo "RX_frames_total_delta=$RB(cum)"
echo TRI3_DONE
