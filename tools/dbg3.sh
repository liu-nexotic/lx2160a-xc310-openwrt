#!/bin/sh
head -3 /tmp/uc0.txt
echo ===FIELDS===
ip netns exec n1 ethtool -S eth2 | grep "dequeued bytes"
echo ===MANUAL===
ip netns exec n1 iperf3 -c 10.99.1.2 -p 6009 -u -b 0 -t 3 2>&1 | tail -2 || echo NEED_SERVER
ip netns exec n2 iperf3 -s -B 10.99.1.2 -p 6009 -D --one-off
sleep 1
ip netns exec n1 iperf3 -c 10.99.1.2 -p 6009 -u -b 0 -t 4 -l 1400 2>&1 | tail -2
