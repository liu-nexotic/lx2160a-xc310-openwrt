#!/bin/sh
# xdp_soak.sh <minutes>
# 30 分钟 XDP 稳定性测试：10G 线速 1514B 单向 eth3->eth2
# 安全绳：XDP 在 minutes+2.5 分钟后自动 detach，保证 LAN 一定恢复
MINS=${1:-30}
P="${BOARD_PASS:?请设置环境变量 BOARD_PASS}"
LAN=enp6s0f1np1; WAN=enp6s0f0np0
F1=$(cat /sys/class/net/$LAN/address); F0=$(cat /sys/class/net/$WAN/address)
LOG=/home/user/xdp_soak.log
CNT=1400000000
: > $LOG

log() { echo "[$(date +%H:%M:%S)] $*" >> $LOG; }

log "=== soak start: ${MINS} min, 1514B, count=$CNT ==="
log "board: $(timeout 10 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 'uptime; grep -c ^processor /proc/cpuinfo; ls -l /tmp/xdprelay | awk "{print \$5}"' 2>/dev/null | tr '\n' ' ')"

# 板子保存计数（attach 之后 SSH 就断了）
timeout 15 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 "
cat /sys/class/net/eth2/statistics/tx_packets > /tmp/s_tx
cat /sys/class/net/eth2/statistics/rx_packets > /tmp/s_e2rx
cat /sys/class/net/eth3/statistics/rx_packets > /tmp/s_rx
cat /sys/class/net/eth3/statistics/tx_packets > /tmp/s_e3tx
ethtool -S eth3 | grep -o 'rx nobuffer discards: [0-9]*' | grep -o '[0-9]*' > /tmp/s_nb
setsid sh -c '(sleep $((MINS*60+150)); /tmp/xdprelay eth3 eth2 detach) >/dev/null 2>&1 &'
/tmp/xdprelay eth3 eth2 >/dev/null 2>&1
echo attached" 2>&1 | tail -1 >> $LOG

sleep 1
tx0=$(cat /sys/class/net/$LAN/statistics/tx_packets)
rx0=$(cat /sys/class/net/$WAN/statistics/rx_packets)

# 配置并启动 pktgen（start 会阻塞，放后台）
echo "$P" | sudo -S sh -c "
echo reset > /proc/net/pktgen/pgctrl
echo 'add_device $LAN' > /proc/net/pktgen/kpktgend_0
echo 'dst_mac $F0' > /proc/net/pktgen/$LAN
echo 'src_mac $F1' > /proc/net/pktgen/$LAN
echo 'src_mac_count 4' > /proc/net/pktgen/$LAN
echo 'udp_src_min 1024' > /proc/net/pktgen/$LAN
echo 'udp_src_max 1027' > /proc/net/pktgen/$LAN
echo 'pkt_size 1514' > /proc/net/pktgen/$LAN
echo 'count $CNT' > /proc/net/pktgen/$LAN
echo 'delay 0' > /proc/net/pktgen/$LAN
echo 'clone_skb 0' > /proc/net/pktgen/$LAN" 2>/dev/null
(echo "$P" | sudo -S sh -c "echo start > /proc/net/pktgen/pgctrl" >/dev/null 2>&1 &)
log "pktgen started"

i=0
while [ $i -lt $((MINS*60)) ]; do
  sleep 60
  i=$((i+60))
  t=$(cat /sys/class/net/$LAN/statistics/tx_packets); r=$(cat /sys/class/net/$WAN/statistics/rx_packets)
  log "t=${i}s sent=$((t-tx0)) recv=$((r-rx0)) usb=$(lsusb 2>/dev/null | wc -l) load=$(cut -d' ' -f1 /proc/loadavg)"
done

echo "$P" | sudo -S sh -c "echo stop > /proc/net/pktgen/pgctrl" 2>/dev/null
sleep 2
tx1=$(cat /sys/class/net/$LAN/statistics/tx_packets); rx1=$(cat /sys/class/net/$WAN/statistics/rx_packets)
log "pktgen stopped: sent=$((tx1-tx0)) recv=$((rx1-rx0))"

# 等自动 detach 后读板子计数
sleep $((MINS*60 > 0 ? 160 : 160))
for n in 1 2 3 4 5 6; do
  if timeout 8 ping -c1 -W1 100.1.0.1 >/dev/null 2>&1; then break; fi
  sleep 20
done
timeout 15 sshpass -p "$P" ssh -o ConnectTimeout=8 root@100.1.0.1 "
a=\$(cat /tmp/s_rx); b=\$(cat /sys/class/net/eth3/statistics/rx_packets)
c=\$(cat /tmp/s_tx); d=\$(cat /sys/class/net/eth2/statistics/tx_packets)
e=\$(cat /sys/class/net/eth3/statistics/tx_packets)
f=\$(cat /sys/class/net/eth2/statistics/rx_packets)
nb0=\$(cat /tmp/s_nb); nb1=\$(ethtool -S eth3 | grep -o 'rx nobuffer discards: [0-9]*' | grep -o '[0-9]*')
echo \"board eth3_rx=\$((b-a)) eth2_tx=\$((d-c)) nobuffer_delta=\$((nb1-nb0))\"
echo \"eth3_rxdrop=\$(cat /sys/class/net/eth3/statistics/rx_dropped) eth2_txdrop=\$(cat /sys/class/net/eth2/statistics/tx_dropped)\"
echo \"uptime=\$(cut -d' ' -f1 /proc/uptime) load=\$(cat /proc/loadavg | cut -d' ' -f1-3)\"
dmesg | tail -3" 2>&1 | tail -6 >> $LOG
log "=== soak done ==="
cat $LOG
