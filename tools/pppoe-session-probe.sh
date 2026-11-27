#!/bin/bash
# ============================================================================
# pppoe-session-probe.sh — 递增探测上游 BRAS/光猫允许的 PPPoE 并发会话数上限
# ----------------------------------------------------------------------------
# 用法:
#   ./pppoe-session-probe.sh <IFACE> <USER> <PASS> [MAX] [WAIT] [IFBASE]
# 例:
#   ./pppoe-session-probe.sh enp1s0f0 <PPPOE_USER> <PPPOE_PASS> 30
#   ./pppoe-session-probe.sh eth2      <PPPOE_USER> <PPPOE_PASS> 40 15
#
# 原理: 在 <IFACE> 上建 macvlan 子接口(每个一个独立 MAC)，逐个起 pppd(PPPoE,
#       同账号)，每加一个等待 WAIT 秒后统计 "已 active 的 ppp 接口数"。
#       连续 FAILN 次计数不增 => 判定到达上限。
# 依赖: pppd + rp-pppoe 插件(pppoe)、iproute2、macvlan(kernel)。
# 输出: 逐步日志到终端；明细在 $LOGDIR；结尾打印结论行。
# ============================================================================
set -u
IFACE=${1:-}; USER=${2:-}; PASS=${3:-}; MAX=${4:-30}; WAIT=${5:-12}; IFBASE=${6:-ppprob}
FAILN=${FAILN:-2}            # 连续多少次"计数不增"判定到达上限
LOGDIR=${LOGDIR:-/tmp/pppoe-probe}
[ -n "$IFACE" ] && [ -n "$USER" ] && [ -n "$PASS" ] || { echo "用法: $0 <IFACE> <USER> <PASS> [MAX] [WAIT] [IFBASE]"; exit 2; }

# 需要 root
if [ "$(id -u)" != 0 ]; then
  exec sudo -E "$0" "$@"
fi

cleanup() {
  echo "[*] 清理 macvlan/pppd ..."
  pkill -f "rp-pppoe.so ${IFBASE}" 2>/dev/null
  killall pppd 2>/dev/null
  for d in /sys/class/net/${IFBASE}*; do
    [ -e "$d" ] && ip link del "$(basename "$d")" 2>/dev/null
  done
}
trap 'echo; echo "[!] 中断"; cleanup; exit 130' INT TERM

mkdir -p "$LOGDIR"; : > "$LOGDIR/summary.txt"

command -v pppd >/dev/null || { echo "缺 pppd"; exit 3; }
ls /usr/lib/pppd/*/rp-pppoe.so >/dev/null 2>&1 || ls /usr/lib/pppd/rp-pppoe.so >/dev/null 2>&1 \
  || { echo "缺 rp-pppoe.so 插件"; exit 3; }

ip link set "$IFACE" up 2>/dev/null
echo "[*] iface=$IFACE user=$USER max=$MAX wait=${WAIT}s logdir=$LOGDIR"

# 统计"当前已 up 的 ppp 接口数"
ppp_up() { ip -o link show up 2>/dev/null | awk -F': ' '{print $2}' | grep -c '^ppp'; }
# 统计"拿到 IP 的 ppp"
ppp_with_ip() { ip -o -4 addr show 2>/dev/null | awk '$2 ~ /^ppp/{print $2}' | sort -u | wc -l; }

cleanup >/dev/null 2>&1; sleep 1

prev=0; stall=0; limit=0
for i in $(seq 1 "$MAX"); do
  mv="${IFBASE}${i}"
  ip link del "$mv" 2>/dev/null
  if ! ip link add link "$IFACE" name "$mv" type macvlan mode bridge 2>/dev/null; then
    echo "[!] 建 macvlan $mv 失败（不支持 macvlan？）"; break
  fi
  ip link set "$mv" up
  setsid pppd plugin rp-pppoe.so "$mv" user "$USER" password "$PASS" \
      noipdefault noauth nodetach persist noaccomp nopcomp \
      >"$LOGDIR/s${i}.log" 2>&1 </dev/null &
  sleep "$WAIT"
  cur=$(ppp_up)
  ipc=$(ppp_with_ip)
  # 取该会话的关键日志行(优先真正的失败/限流线索,忽略正常的正常断开噪声)
  key=$(grep -aiE "authentication failed|auth failed|can't find user|no authentication|Too many|too many session|session limit|max.?session|denied|no matching|rcvd .*PADT|received PADT" "$LOGDIR/s${i}.log" 2>/dev/null | tail -1)
  [ -z "$key" ] && grep -aqiE "authentication succeeded|remote message" "$LOGDIR/s${i}.log" 2>/dev/null && key="auth OK"
  echo "[$i] up=$cur ip=$ipc  ${key:+<< $key >>}"
  echo "$i up=$cur ip=$ipc ${key}" >> "$LOGDIR/summary.txt"
  if [ "$cur" -gt "$prev" ]; then
    limit=$cur; stall=0
  else
    stall=$((stall+1))
    if [ "$stall" -ge "$FAILN" ]; then
      echo "[=] 连续 $FAILN 次无新增，判定上限 = $limit"
      break
    fi
  fi
  prev=$cur
done

echo
echo "================ 结论 ================"
echo "IFACE           : $IFACE"
echo "账号            : $USER"
echo "成功并发会话数   : $limit"
echo "拿到IP的会话数   : $(ppp_with_ip)"
echo "明细日志         : $LOGDIR/{s*.log,summary.txt}"
echo "（保留 macvlan/pppd 未清；如需清理: pkill -f rp-pppoe.so; ip link del ${IFBASE}*）"
