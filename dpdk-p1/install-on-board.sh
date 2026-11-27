#!/bin/sh
# install-on-board.sh —— 压测结束后：把 XDP 工具固化到板卡 rootfs，并取回二进制
# 前提：XDP 已卸载（板卡 LAN 可达）
P="${BOARD_PASS:?请设置环境变量 BOARD_PASS}"
B=root@100.1.0.1
STAGE=/tmp/opencode/fw-v6
mkdir -p $STAGE/xdp-tools

echo "=== 1. 检查板卡可达/空间 ==="
timeout 10 sshpass -p "$P" ssh -o ConnectTimeout=8 $B 'df -h / | tail -1; ls -l /tmp/xdprelay' 2>&1 | tail -3

echo "=== 2. 安装到 /usr/bin（持久化）==="
timeout 30 sshpass -p "$P" ssh -o ConnectTimeout=8 $B '
install -m 755 /tmp/xdprelay /usr/bin/xdprelay
mkdir -p /root/xdp-tools
ls -l /usr/bin/xdprelay
' 2>&1 | tail -3

echo "=== 3. 推送脚本 ==="
timeout 30 sshpass -p "$P" ssh -o ConnectTimeout=8 $B 'cat > /root/xdp-tools/xdp-on.sh' < $STAGE/rootfs/root/xdp-tools/xdp-on.sh
timeout 30 sshpass -p "$P" ssh -o ConnectTimeout=8 $B 'cat > /root/xdp-tools/xdp-off.sh' < $STAGE/rootfs/root/xdp-tools/xdp-off.sh
timeout 30 sshpass -p "$P" ssh -o ConnectTimeout=8 $B 'cat > /root/xdp-tools/README.md' < $STAGE/rootfs/root/xdp-tools/README.md
timeout 20 sshpass -p "$P" ssh -o ConnectTimeout=8 $B 'chmod 755 /root/xdp-tools/*.sh; ls -l /root/xdp-tools/; /usr/bin/xdprelay 2>&1 | head -2' 2>&1 | tail -6

echo "=== 4. 取回二进制到 PC ==="
timeout 60 sshpass -p "$P" ssh -o ConnectTimeout=8 $B 'cat /tmp/xdprelay' > $STAGE/xdp-tools/xdprelay
SZ=$(stat -c %s $STAGE/xdp-tools/xdprelay)
echo "xdprelay: $SZ bytes"
[ "$SZ" -gt 100000 ] || { echo "取回失败"; exit 1; }
file $STAGE/xdp-tools/xdprelay
cp $STAGE/rootfs/root/xdp-tools/xdp-on.sh $STAGE/rootfs/root/xdp-tools/xdp-off.sh $STAGE/rootfs/root/xdp-tools/README.md $STAGE/xdp-tools/
sha256sum $STAGE/xdp-tools/xdprelay
echo "=== 完成 ==="
