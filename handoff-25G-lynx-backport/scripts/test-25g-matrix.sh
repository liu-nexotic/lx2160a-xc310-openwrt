#!/bin/sh
# test-25g-matrix.sh —— 板上执行：25G↔10G 切换验收矩阵（内核回迁后）
# 强制纪律（违反会像 10-11 上午那样把 MC/SerDes 玩挂）：
#   - 一次只动一个口；两次切换间隔 >=10s；
#   - 串口必须在线（本脚本每步 pause 让你确认 carrier）；
#   - 任一步 carrier 异常/链路反复 → 立即 Ctrl-C，跑 rollback-itb.sh + 冷启动。
# 前置：新内核已刷入；ITB=phy2；DAC 连接 eth0↔eth1（离 PCIe 最远的两个笼）
pause(){ printf "\n>>> %s\n    执行后检查另一端 carrier，回车继续（Ctrl-C 中止）: " "$1"; read _; }

echo "=== 基线：两口当前速率/能力 ==="
for e in eth0 eth1; do echo "-- $e"; ethtool $e | grep -E 'Supported link|Speed|Link detected|Auto'; done
echo "期望：Supported 出现 25000baseCR/SR/LR/ER（=回迁成功，硬件 25G 网可用）"
echo "若仍只有 10G：说明该 lane 的 PLL 无 12G_25GVCO 网 → 硬件不支 25G，停止实验并记录"
pause "确认 Supported 含 25G，继续"

echo "=== 步骤1 双端 10G 起链 ==="
ip link set eth0 down; ip link set eth1 down; sleep 2
ip link set eth0 up;   ip link set eth1 up;   sleep 3
cat /sys/class/net/eth0/carrier /sys/class/net/eth1/carrier
pause "期望两个 1（10G 回环 up）"

echo "=== 步骤2 eth0 单侧升 25G（对端仍 10G，应失锁）==="
ethtool -s eth0 speed 25000 duplex full
sleep 3
echo "eth0 speed=$(cat /sys/class/net/eth0/speed 2>/dev/null) carrier=$(cat /sys/class/net/eth0/carrier 2>/dev/null)"
pause "期望 carrier=0（速率不匹配，正常）"

echo "=== 步骤3 eth1 也升 25G（双 25G 应 up）==="
ethtool -s eth1 speed 25000 duplex full
sleep 5
echo "eth0=$(cat /sys/class/net/eth0/speed 2>/dev/null)/c$(cat /sys/class/net/eth0/carrier 2>/dev/null)  eth1=$(cat /sys/class/net/eth1/speed 2>/dev/null)/c$(cat /sys/class/net/eth1/carrier 2>/dev/null)"
pause "期望两 25000 + carrier=1 ← 25G 成立判据"

echo "=== 步骤4 单侧降回 10G（应失锁）==="
ethtool -s eth0 speed 10000 duplex full; sleep 3
echo "carrier eth0=$(cat /sys/class/net/eth0/carrier 2>/dev/null)"
pause "期望 0"

echo "=== 步骤5 双 10G 恢复 ==="
ethtool -s eth1 speed 10000 duplex full; sleep 3
echo "eth0=$(cat /sys/class/net/eth0/speed 2>/dev/null) eth1=$(cat /sys/class/net/eth1/speed 2>/dev/null) c=$(cat /sys/class/net/eth0/carrier 2>/dev/null)$(cat /sys/class/net/eth1/carrier 2>/dev/null)"
pause "期望两 10000 + carrier=1"

echo "=== 反复切换 50 次稳定性（每口间隔 >=10s，串行）==="
i=1; while [ $i -le 50 ]; do
  ethtool -s eth0 speed 25000 duplex full; sleep 5
  ethtool -s eth1 speed 25000 duplex full; sleep 5
  C=$(cat /sys/class/net/eth0/carrier 2>/dev/null)
  echo "[$i] 25G carrier=$C speed=$(cat /sys/class/net/eth0/speed 2>/dev/null)"
  ethtool -s eth0 speed 10000 duplex full; sleep 5
  ethtool -s eth1 speed 10000 duplex full; sleep 5
  echo "[$i] 10G carrier=$(cat /sys/class/net/eth0/carrier 2>/dev/null) speed=$(cat /sys/class/net/eth0/speed 2>/dev/null)"
  [ "$C" != "1" ] && { echo "!!! 第 $i 轮 25G 未起链，中止并回退"; exit 1; }
  i=$((i+1))
done
echo "=== 全部通过：25G↔10G 运行时切换成立 ==="
