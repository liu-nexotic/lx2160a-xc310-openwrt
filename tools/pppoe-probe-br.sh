#!/bin/sh
# pppoe-probe-br.sh — 板端(无macvlan)用 veth+bridge 递增探测 PPPoE 会话上限
# 用法: sh pppoe-probe-br.sh <IF> <USER> <PASS> [MAX] [WAIT]
#       sh pppoe-probe-br.sh stop        # 清理
BR=brppp; PREF=vpp; FAILN=${FAILN:-2}; LOG=${LOG:-/tmp/pppoe-probe}
PLG=$(ls /usr/lib/pppd/*/pppoe.so /usr/lib/pppd/*/rp-pppoe.so 2>/dev/null | head -1)

cleanup(){
  killall pppd 2>/dev/null
  for d in /sys/class/net/$PREF* /sys/class/net/vpc*; do [ -e "$d" ] && ip link del "$(basename "$d")" 2>/dev/null; done
  ip link set "${IF:-eth0}" nomaster 2>/dev/null
  ip link del $BR 2>/dev/null
}

if [ "${1:-}" = "stop" ]; then cleanup; echo stopped; exit 0; fi

IF=${1:-eth0}; USER=${2:?user}; PASS=${3:?pass}; MAX=${4:-20}; WAIT=${5:-12}
[ -n "$PLG" ] || { echo "no pppoe plugin"; exit 3; }
mkdir -p $LOG
trap 'echo INT; cleanup; exit 130' INT TERM
cleanup; sleep 1
echo "iface=$IF plugin=$PLG max=$MAX wait=${WAIT}s"
ip link add name $BR type bridge 2>/dev/null
ip link set $BR type bridge forward_delay 0 2>/dev/null
ip link set $BR up; ip link set $IF master $BR; ip link set $IF up; sleep 2

ppp_up(){ ip -o link show up 2>/dev/null | awk -F': ' '{print $2}' | grep -c '^ppp'; }
prev=0; stall=0; lim=0; i=1
while [ $i -le $MAX ]; do
  vp=$PREF$i; vc=vpc$i
  ip link del $vp 2>/dev/null
  ip link add $vp type veth peer name $vc 2>/dev/null || { echo "veth create FAIL"; break; }
  ip link set $vp address "02:$(printf %02x $i):00:00:00:01"
  ip link set $vc master $BR 2>/dev/null; ip link set $vc up; ip link set $vp up
  : > $LOG/s$i.log
  pppd plugin $PLG $vp user "$USER" password "$PASS" noipdefault noauth persist noaccomp nopcomp debug logfile $LOG/s$i.log >/dev/null 2>&1 &
  sleep $WAIT
  cur=$(ppp_up)
  got=$(grep -acE "PADS|authentication succeeded|SUCCESS" $LOG/s$i.log 2>/dev/null)
  rej=$(grep -aoE "TOO MANY CONNECTIONS|Too many connections|session limit|maximum sessions|AuthNak .*|Authentication failed|denied" $LOG/s$i.log 2>/dev/null | tail -1)
  echo "[$i] up=$cur got=${got:-0} mac=02:$(printf %02x $i):00:00:00:01 ${rej:+<< $rej >>}"
  if [ -n "$rej" ] && [ "$cur" -le "$prev" ]; then echo "=> BRAS 拒绝, 判定上限 = $prev  ($rej)"; break; fi
  if [ "$cur" -gt "$prev" ]; then lim=$cur; stall=0; else stall=$((stall+1)); [ $stall -ge $FAILN ] && { echo "=> no growth x$FAILN, stop"; break; }; fi
  prev=$cur; i=$((i+1))
done
echo "=== RESULT: max ppp-up = $lim (iface $IF account $USER) ==="
echo "logs=$LOG/  | cleanup: sh $0 stop"
