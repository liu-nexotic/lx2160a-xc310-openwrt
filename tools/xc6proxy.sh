#!/bin/sh
# XC310: lan 主机公网 IPv6（上游单 /64 无 PD 场景：NDP proxy + /128 回程路由）
# 用法：xc6proxy.sh [-w] [host-ip]   -w=等待 wan6 就绪；host 默认 2001:db8:100::158
WAN=eth0; LAN=br-lan
WAIT=0; HOST=
while [ $# -gt 0 ]; do
  case "$1" in
    -w) WAIT=1 ;;
    *)  HOST="$1" ;;
  esac
  shift
done
HOST="${HOST:-2001:db8:100::158}"
if [ "$WAIT" = 1 ]; then
  i=0
  while [ $i -lt 90 ]; do
    ip -6 route show default dev $WAN 2>/dev/null | grep -q via && break
    sleep 2; i=$((i+2))
  done
fi
sysctl -w net.ipv6.conf.$WAN.proxy_ndp=1 >/dev/null
GW=$(ip -6 route show default dev $WAN 2>/dev/null | awk '/via/{for(i=1;i<NF;i++) if($i=="via"){print $(i+1); exit}}')
[ -n "$GW" ] && ip -6 route replace default via $GW dev $WAN
ip -6 neigh add proxy $HOST dev $WAN 2>/dev/null
ip -6 route replace $HOST/128 dev $LAN
ip -6 rule show | grep -q "from $HOST" || ip -6 rule add from $HOST table main priority 100
echo "xc6proxy: host=$HOST gw=${GW:-N/A} ok"
