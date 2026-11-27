#!/bin/sh
# 启用 XDP 快速转发：eth3(入口) -> eth2(出口)
# 用法: xdp-on.sh [分钟]    默认 10 分钟，到点自动卸载
# 安全绳：挂载后 LAN(eth3) 的普通流量会被整体重定向到 eth2，
#         所以必须依靠定时自动卸载恢复，切勿设置为 0 或长期挂载。
MIN=${1:-10}
[ -f /usr/bin/xdprelay ] || { echo "缺少 /usr/bin/xdprelay"; exit 1; }
setsid sh -c "(sleep $((MIN*60)); /usr/bin/xdprelay eth3 eth2 detach) >/dev/null 2>&1 &"
/usr/bin/xdprelay eth3 eth2
echo "XDP 已挂载: eth3 -> eth2，${MIN} 分钟后自动卸载"
