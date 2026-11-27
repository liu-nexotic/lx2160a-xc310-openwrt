#!/bin/sh
# nic_health.sh <minutes>
# 每 60 秒记录 XXV710 的链路状态/错误计数/温度，用于判断过热断流
MINS=${1:-40}
P="${BOARD_PASS:?请设置环境变量 BOARD_PASS}"
LAN=enp6s0f1np1; WAN=enp6s0f0np0
LOG=/home/user/nic_health.log
: > $LOG

echo "[$(date +%T)] === NIC health monitor start (${MINS} min) ===" >> $LOG
echo "[$(date +%T)] carrier_changes initial: lan=$(cat /sys/class/net/$LAN/carrier_changes) wan=$(cat /sys/class/net/$WAN/carrier_changes)" >> $LOG
echo "[$(date +%T)] hwmon devices: $(ls /sys/class/hwmon/*/name 2>/dev/null | xargs -r -n1 cat 2>/dev/null | tr '\n' ' ')" >> $LOG

i=0
while [ $i -lt $((MINS*60)) ]; do
  sleep 60
  i=$((i+60))
  T=$(date +%T)
  cc_l=$(cat /sys/class/net/$LAN/carrier_changes); cc_w=$(cat /sys/class/net/$WAN/carrier_changes)
  sp_l=$(cat /sys/class/net/$LAN/speed 2>/dev/null); sp_w=$(cat /sys/class/net/$WAN/speed 2>/dev/null)
  err=$(echo "$P" | sudo -S cat /sys/class/net/$LAN/statistics/rx_errors 2>/dev/null)
  crc=$(echo "$P" | sudo -S ethtool -S $LAN 2>/dev/null | awk '/rx_crc_errors|rx_errors|link_down_events|rx_length_errors/{printf "%s=%s ", $1, $2}')
  temp=$(echo "$P" | sudo -S ethtool -m $LAN 2>/dev/null | awk -F: '/Temperature/{print $2}' | head -1 | tr -d ' ')
  cpu=$(sensors 2>/dev/null | awk -F'[+°]' '/Package id 0/{print $2; exit}')
  echo "[$T] t=${i}s speed lan=${sp_l} wan=${sp_w} carrier_chg lan=${cc_l} wan=${cc_w} rxerr=${err} ${crc} sfp_temp=${temp} cpu=${cpu}" >> $LOG
done
echo "[$(date +%T)] === monitor done ===" >> $LOG
