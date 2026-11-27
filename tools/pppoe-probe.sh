#!/bin/sh
# ============================================================================
# pppoe-probe.sh — 灵活探测上游 BRAS/光猫 允许的 PPPoE 并发会话上限
# ----------------------------------------------------------------------------
# 自适应能力:
#   * 多MAC方式自动选: vlan > macvlan > ipvlan > veth+bridge > same(单路)
#   * 自动定位 pppd 的 pppoe 插件 (pppoe.so / rp-pppoe.so)
#   * 自动挑上行网卡(UP+carrier+无非管理IPv4), 也可 -i 指定
#   * busybox / 完整 Linux 均可 (pkill 缺失时用内置 PID 跟踪)
#   * 支持单账号或多账号(-a 可多次 / -A 文件), 支持可选 Service/AC/VLAN
#   * 预检: 单路先试, 收不到 PADO 时给出"光猫路由模式/接错口/VLAN"提示
#
# 用法:
#   sh pppoe-probe.sh -i eth0 -a user:pass -n 20 -w 10
#   sh pppoe-probe.sh -a u1:p1 -a u2:p2 -A more.txt        # 多账号轮流
#   sh pppoe-probe.sh -i eth0 -v 41 -a user:pass           # VLAN 41 tagged PPPoE
#   sh pppoe-probe.sh -m veth -i eth0 -a user:pass         # 强制某种多MAC方式
#   sh pppoe-probe.sh stop                                 # 清理所有残留
#
# 选项:
#   -i IF     上行网卡        -a u:p 账号(可多次)   -A FILE 账号文件(user:pass每行)
#   -n MAX    最多尝试数(20)  -w SEC 每路等待(10)   -m auto|vlan|macvlan|ipvlan|veth|same
#   -v VLAN   VLAN id(0=不封) -s SVC Service-Name   -c AC  AC-Name
#   -L        保留会话(默认测完清理)                -T 强制测完清理
# ============================================================================
set -u
PREF=pd          # 生成设备名前缀
BRIDGE=pb0       # veth 模式用的网桥
BASE=/tmp/pppoe-probe
MAX=20; WAIT=10; MODE=auto; VLAN=0; SVC=""; ACN=""; IF=""; LEAVE=0
mkdir -p "$BASE" 2>/dev/null
: > "$BASE/accts.$$"

cleanup_all(){
  [ -f "$BASE/pids" ] && { for p in $(cat "$BASE/pids" 2>/dev/null); do kill "$p" 2>/dev/null; done; rm -f "$BASE/pids"; sleep 1; }
  [ -f "$BASE/devs" ] && { for d in $(cat "$BASE/devs" 2>/dev/null); do ip link del "$d" 2>/dev/null; done; rm -f "$BASE/devs"; }
  if [ -f "$BASE/env" ]; then
    SIF=$(sed -n 's/^SIF=//p' "$BASE/env"); SBR=$(sed -n 's/^SBR=//p' "$BASE/env")
    [ -n "${SIF:-}" ] && ip link set "$SIF" nomaster 2>/dev/null
    [ -n "${SBR:-}" ] && ip link del "$SBR" 2>/dev/null
    rm -f "$BASE/env"
  fi
}
case "${1:-}" in stop|cleanup) cleanup_all; echo "stopped"; exit 0;; esac

while getopts "i:a:A:n:w:m:v:s:c:LT" o; do
  case $o in
    i) IF=$OPTARG;; a) printf '%s\n' "$OPTARG" >> "$BASE/accts.$$";;
    A) cat "$OPTARG" >> "$BASE/accts.$$" 2>/dev/null;;
    n) MAX=$OPTARG;; w) WAIT=$OPTARG;; m) MODE=$OPTARG;; v) VLAN=$OPTARG;;
    s) SVC=$OPTARG;; c) ACN=$OPTARG;; L) LEAVE=1;; T) LEAVE=0;;
    *) echo "bad opt"; exit 2;;
  esac
done
grep -v '^[[:space:]]*$' "$BASE/accts.$$" > "$BASE/accts"; rm -f "$BASE/accts.$$"
NACC=$(wc -l < "$BASE/accts" 2>/dev/null); [ "${NACC:-0}" -gt 0 ] || { echo "需要 -a user:pass (或 -A 文件)"; exit 2; }

# --- pppd / 插件定位 ---
command -v pppd >/dev/null 2>&1 || { echo "没有 pppd"; exit 3; }
PLG=""
for p in /usr/lib/pppd/*/rp-pppoe.so /usr/lib/pppd/*/pppoe.so /usr/lib/pppd/rp-pppoe.so /usr/lib/*/pppd/*/rp-pppoe.so /lib/pppd/*/rp-pppoe.so; do
  [ -e "$p" ] && { PLG=$p; break; }
done
[ -n "$PLG" ] || { echo "找不到 pppoe 插件(pppoe.so/rp-pppoe.so)"; exit 3; }

# --- 网卡自动挑选 ---
if [ -z "$IF" ]; then
  for d in /sys/class/net/*; do
    n=$(basename "$d")
    case $n in lo|ppp*|br-*|veth*|tun*|tap*|sit*|teql*|$PREF*|$BRIDGE) continue;; esac
    case $n in eth*|en*|lan*|wan*) : ;; *) continue;; esac
    [ "$(cat "$d/carrier" 2>/dev/null)" = 1 ] || continue
    if ! ip -o -4 addr show dev "$n" 2>/dev/null | grep -q .; then IF=$n; break; fi
  done
  [ -n "$IF" ] || IF=eth0
fi
ip link set "$IF" up 2>/dev/null

# --- 多MAC方式探测 ---
probe(){ ip link add link "$IF" name "${PREF}t" "$@" 2>/dev/null && { ip link del "${PREF}t" 2>/dev/null; return 0; }; return 1; }
veth_ok(){ ip link add "${PREF}v" type veth peer name "${PREF}vp" 2>/dev/null && { ip link del "${PREF}v" 2>/dev/null; return 0; }; return 1; }
if [ "$MODE" = auto ]; then
  if   [ "${VLAN:-0}" -gt 0 ];          then MODE=vlan
  elif probe type macvlan mode bridge;  then MODE=macvlan
  elif probe type ipvlan mode l2;       then MODE=ipvlan
  elif veth_ok;                         then MODE=veth
  else MODE=same; fi
fi
echo "[*] iface=$IF plugin=$PLG mode=$MODE vlan=$VLAN max=$MAX wait=${WAIT}s accounts=$NACC"
case $MODE in same) echo "[!] same 模式(单MAC)通常只会上1路(内核pppoe会话冲突)";; esac
SVCARG=""; [ -n "$SVC" ] && SVCARG="rp_pppoe_service $SVC"
ACNARG=""; [ -n "$ACN" ] && ACNARG="rp_pppoe_ac $ACN"

# 准备 veth 网桥
cleanup_all; : > "$BASE/pids"; : > "$BASE/devs"; rm -f "$BASE"/s*.log
if [ "$MODE" = veth ]; then  ip link add name "$BRIDGE" type bridge 2>/dev/null
  ip link set "$BRIDGE" type bridge forward_delay 0 2>/dev/null
  ip link set "$BRIDGE" up; ip link set "$IF" master "$BRIDGE"; sleep 1
  echo "SIF=$IF" > "$BASE/env"; echo "SBR=$BRIDGE" >> "$BASE/env"
fi

ppp_up(){ ip -o link show up 2>/dev/null | awk -F': ' '{print $2}' | grep -c '^ppp'; }

prev=0; stall=0; lim=0; i=1
while [ $i -le "$MAX" ]; do
  acc=$(sed -n "$(( (i-1) % NACC + 1 ))p" "$BASE/accts")
  u=${acc%%:*}; p=${acc#*:}
  mac="02:00:00:00:$(printf '%02x' $((i % 256))):01"
  dev=""
  case $MODE in
    macvlan) dev="${PREF}${i}"; ip link add link "$IF" name "$dev" type macvlan mode bridge 2>/dev/null;;
    ipvlan)  dev="${PREF}${i}"; ip link add link "$IF" name "$dev" type ipvlan mode l2 2>/dev/null;;
    vlan)    dev="${PREF}${i}"; ip link add link "$IF" name "$dev" type vlan id "$VLAN" 2>/dev/null;;
    veth)    dev="${PREF}${i}"; vc="${PREF}${i}p"; ip link add "$dev" type veth peer name "$vc" 2>/dev/null;;
    same)    dev="$IF";;
  esac
  if [ -z "$dev" ]; then echo "[$i] 建设备失败"; break; fi
  case $MODE in
    macvlan|ipvlan|vlan) ip link set "$dev" address "$mac" 2>/dev/null; ip link set "$dev" up;;
    veth) ip link set "$dev" address "$mac" 2>/dev/null; ip link set "$vc" master "$BRIDGE"; ip link set "$vc" up; ip link set "$dev" up;;
  esac
  [ "$dev" != "$IF" ] && echo "$dev" >> "$BASE/devs"; [ -n "${vc:-}" ] && echo "$vc" >> "$BASE/devs"; unset vc
  : > "$BASE/s$i.log"
  pppd plugin "$PLG" "$dev" user "$u" password "$p" noipdefault noauth persist nodetach \
       noaccomp nopcomp lcp-echo-interval 0 $SVCARG $ACNARG \
       debug logfile "$BASE/s$i.log" >/dev/null 2>&1 &
  echo $! >> "$BASE/pids"
  sleep "$WAIT"
  cur=$(ppp_up)
  got=$(grep -acE "PADS|authentication succeeded|SUCCESS|local  IP" "$BASE/s$i.log" 2>/dev/null)
  rej=$(grep -aoE "TOO MANY CONNECTIONS|Too many connections|session limit|maximum sessions|AuthNak .*|Authentication failed|denied|no PADO|Timeout waiting for PADO" "$BASE/s$i.log" 2>/dev/null | tail -1)
  echo "[$i] up=$cur got=${got:-0} acct=$u mac=$mac ${rej:+<< $rej >>}"
  if [ -n "$rej" ] && [ "$cur" -le "$prev" ]; then echo "=> BRAS/链路拒绝, 判定上限=$prev ($rej)"; break; fi
  if [ "$cur" -gt "$prev" ]; then lim=$cur; stall=0; else stall=$((stall+1)); [ $stall -ge 2 ] && { echo "=> 连续2次不增, 判定上限=$lim"; break; }; fi
  prev=$cur; i=$((i+1))
done

echo "================ RESULT ================"
echo "iface=$IF  mode=$MODE  account(s)=$NACC"
echo "并发上限(ppp up)=$lim"
grep -aoE "TOO MANY CONNECTIONS|Too many connections|AuthNak .*" "$BASE"/s*.log 2>/dev/null | tail -1
if grep -lq "no PADO\|Timeout waiting for PADO" "$BASE/s1.log" 2>/dev/null; then
  echo "[提示] 第1路就收不到 PADO: 检查 光猫是否桥接/接的是否桥接口/是否需 VLAN(-v)/光纤链路"
fi
if [ "$LEAVE" = 1 ]; then echo "会话已保留; 清理: sh $0 stop"; else cleanup_all; echo "已清理 (测试会话已下线)"; fi
