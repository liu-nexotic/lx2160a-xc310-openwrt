#!/bin/sh
cd /tmp
wget -q -O taskset http://192.168.120.104:8888/taskset && chmod +x taskset
# servers in n2 (8 ports)
for p in 6001 6002 6003 6004 6005 6006 6007 6008; do ip netns exec n2 iperf3 -s -B 10.99.1.2 -p $p -D --one-off >/dev/null 2>&1; done
sleep 1
# helpers: hw byte sampler
hw_tx(){ ip netns exec n1 ethtool -S eth2 | awk "/tx dequeued bytes/{print \$3}"; }
hw_rx(){ ip netns exec n2 ethtool -S eth3 | awk "/rx frames ok|rx frames:/{print \$3; exit}"; }
B0=$(hw_tx); t0=$(cut -d. -f1 /proc/uptime)
# 8 UDP clients pinned to 8 different CPU groups
i=0
for p in 6001 6002 6003 6004 6005 6006 6007 6008; do
  m=$((1 << $i))
  M=$(printf "%x" $m)
  ip netns exec n1 /tmp/taskset $M iperf3 -c 10.99.1.2 -p $p -u -b 0 -l 1400 -t 6 --logfile /tmp/uc$i.txt >/dev/null 2>&1 &
  i=$((i+1))
done
wait
B1=$(hw_tx); t1=$(cut -d. -f1 /proc/uptime)
DT=$((t1-t0)); [ $DT -le 0 ] && DT=1
RATE=$(( (B1-B0)*8/DT/1000000 ))
echo "HW_TX_RATE_Mbps=$RATE"
echo "UDP client sums:"
grep -h "SUM.*sender" /tmp/uc*.txt | awk "{s+=\$5} END{print \"client_sum:\",s,\"Gbps\"}"
echo TCP8_DONE
