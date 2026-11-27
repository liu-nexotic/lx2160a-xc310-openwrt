#!/bin/sh
# xdp_line_test.sh <pkt_size> <count> <detach_sec>
# 在 PC 上执行：挂 XDP -> pktgen 打流 -> 等自动卸载 -> 汇总三点计数
SIZE=${1:-1514}; CNT=${2:-1000000}; DET=${3:-25}; FLOWS=${4:-4}
P="${BOARD_PASS:?请设置环境变量 BOARD_PASS}"
LAN=enp6s0f1np1; WAN=enp6s0f0np0
F1=$(cat /sys/class/net/$LAN/address); F0=$(cat /sys/class/net/$WAN/address)

timeout 15 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 \
 "cat /sys/class/net/eth2/statistics/tx_packets > /tmp/t_tx; cat /sys/class/net/eth3/statistics/rx_packets > /tmp/t_rx; setsid sh -c '(sleep $DET; /tmp/xdprelay eth3 eth2 detach) >/dev/null 2>&1 &'; /tmp/xdprelay eth3 eth2 >/dev/null 2>&1; echo attached" 2>&1 | tail -1

sleep 1
rx0=$(cat /sys/class/net/$WAN/statistics/rx_packets)
cd /home/user && ./pg3.sh $LAN "$F0" "$F1" $SIZE $CNT 0 $FLOWS
rx1=$(cat /sys/class/net/$WAN/statistics/rx_packets)
sleep $((DET + 2))
timeout 15 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 \
 "a=\$(cat /tmp/t_tx); b=\$(cat /sys/class/net/eth2/statistics/tx_packets); c=\$(cat /tmp/t_rx); d=\$(cat /sys/class/net/eth3/statistics/rx_packets);
  echo \"size=$SIZE sent=$CNT|board_eth3_rx=\$((d-c)) board_eth2_tx=\$((b-a)) loss=\$(( (d-c)-(b-a) ))\"" 2>&1 | tail -1
echo "PC_WAN_rx_delta=$((rx1-rx0))"
