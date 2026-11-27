#!/bin/sh
# xdp_dual_test.sh <pkt_size> <per_port_count> <detach_sec>
# 双向：PC f1 -> 板 eth3 -> XDP -> eth2 -> PC f0
#       PC f0 -> 板 eth2 -> XDP -> eth3 -> PC f1
SIZE=${1:-64}; CNT=${2:-3000000}; DET=${3:-30}
P="${BOARD_PASS:?请设置环境变量 BOARD_PASS}"
LAN=enp6s0f1np1; WAN=enp6s0f0np0
F1=$(cat /sys/class/net/$LAN/address); F0=$(cat /sys/class/net/$WAN/address)

# 板子：保存计数 + 双向挂 XDP
timeout 20 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 "
cat /sys/class/net/eth2/statistics/rx_packets > /tmp/d_e2rx
cat /sys/class/net/eth2/statistics/tx_packets > /tmp/d_e2tx
cat /sys/class/net/eth3/statistics/rx_packets > /tmp/d_e3rx
cat /sys/class/net/eth3/statistics/tx_packets > /tmp/d_e3tx
ip link set eth2 promisc on
setsid sh -c '(sleep $DET; /tmp/xdprelay eth3 eth2 detach; /tmp/xdprelay eth2 eth3 detach) >/dev/null 2>&1 &'
/tmp/xdprelay eth3 eth2 >/dev/null 2>&1
/tmp/xdprelay eth2 eth3 >/dev/null 2>&1
echo dual_attached" 2>&1 | tail -1

sleep 1
tx0_lan=$(cat /sys/class/net/$LAN/statistics/tx_packets); tx0_wan=$(cat /sys/class/net/$WAN/statistics/tx_packets)
rx0_lan=$(cat /sys/class/net/$LAN/statistics/rx_packets); rx0_wan=$(cat /sys/class/net/$WAN/statistics/rx_packets)

echo "$P" | sudo -S sh -c "
echo reset > /proc/net/pktgen/pgctrl
echo 'add_device $LAN' > /proc/net/pktgen/kpktgend_0
echo 'add_device $WAN' > /proc/net/pktgen/kpktgend_1
for d in $LAN $WAN; do
  if [ \$d = $LAN ]; then D=$F0; S=$F1; else D=$F1; S=$F0; fi
  echo \"dst_mac \$D\" > /proc/net/pktgen/\$d
  echo \"src_mac \$S\" > /proc/net/pktgen/\$d
  echo 'src_mac_count 8' > /proc/net/pktgen/\$d
  echo 'udp_src_min 1024' > /proc/net/pktgen/\$d
  echo 'udp_src_max 1031' > /proc/net/pktgen/\$d
  echo \"pkt_size $SIZE\" > /proc/net/pktgen/\$d
  echo \"count $CNT\" > /proc/net/pktgen/\$d
  echo 'delay 0' > /proc/net/pktgen/\$d
  echo 'clone_skb 0' > /proc/net/pktgen/\$d
done
echo start > /proc/net/pktgen/pgctrl" 2>/dev/null

# 等两个线程都发完
i=0
while [ $i -lt 120 ]; do
  a=$(cat /sys/class/net/$LAN/statistics/tx_packets); b=$(cat /sys/class/net/$WAN/statistics/tx_packets)
  [ $((a-tx0_lan)) -ge "$CNT" ] && [ $((b-tx0_wan)) -ge "$CNT" ] && break
  sleep 0.2; i=$((i+1))
done
echo "$P" | sudo -S sh -c "echo stop > /proc/net/pktgen/pgctrl" 2>/dev/null

tx1_lan=$(cat /sys/class/net/$LAN/statistics/tx_packets); tx1_wan=$(cat /sys/class/net/$WAN/statistics/tx_packets)
rx1_lan=$(cat /sys/class/net/$LAN/statistics/rx_packets); rx1_wan=$(cat /sys/class/net/$WAN/statistics/rx_packets)
echo "PC: f1_sent=$((tx1_lan-tx0_lan)) f0_sent=$((tx1_wan-tx0_wan)) f0_recv=$((rx1_wan-rx0_wan)) f1_recv=$((rx1_lan-rx0_lan))"

sleep $((DET + 2))
timeout 20 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 "
a=\$(cat /tmp/d_e3rx); b=\$(cat /sys/class/net/eth3/statistics/rx_packets)
c=\$(cat /tmp/d_e2rx); d=\$(cat /sys/class/net/eth2/statistics/rx_packets)
e=\$(cat /tmp/d_e2tx); f=\$(cat /sys/class/net/eth2/statistics/tx_packets)
g=\$(cat /tmp/d_e3tx); h=\$(cat /sys/class/net/eth3/statistics/tx_packets)
echo \"board: eth3_rx=\$((b-a)) eth3_tx=\$((h-g)) eth2_rx=\$((d-c)) eth2_tx=\$((f-e))\"
ip link set eth2 promisc off
echo \"nobuffer=\$(ethtool -S eth3 | grep -o 'rx nobuffer discards: [0-9]*')\"" 2>&1 | tail -2
