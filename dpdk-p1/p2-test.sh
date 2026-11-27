#!/bin/sh
# P2: 容器级 VFIO 绑定 + DPDK 探测 + 自动恢复
# 安全网: 独立看门狗 200s 后强制重启; 正常路径结束也会重启
LOG=/root/p2.log
exec >>$LOG 2>&1
echo "================ P2 START $(date) ================"

# 0) 看门狗：无论发生什么，200 秒后强制重启回到正常状态
(sleep 200; echo "WATCHDOG FIRED" >> $LOG; reboot -f) &
WD=$!
echo "watchdog pid=$WD"

# 1) 大页
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages
mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
grep HugePages_Total /proc/meminfo

# 2) 清理上次实验：dpni.2 还原
if [ -e /sys/bus/fsl-mc/devices/dpni.2/driver_override ]; then
  echo dpni.2 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>/dev/null
  echo "" > /sys/bus/fsl-mc/devices/dpni.2/driver_override 2>/dev/null
  echo dpni.2 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/bind 2>/dev/null
fi
sleep 1
echo "--- 清理后 ---"; ls /sys/class/net/ | tr '\n' ' '; echo

# 3) 卸载 dprc.1 内核驱动（eth0-3 将消失）
echo "--- unbind dprc.1 from fsl_mc_dprc ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind 2>&1
sleep 2
echo "剩余 fsl-mc 设备数: $(ls /sys/bus/fsl-mc/devices/ | wc -l)"
echo "net: $(ls /sys/class/net/ | tr '\n' ' ')"

# 4) 绑定 dprc.1 到 vfio-fsl-mc
echo "--- bind dprc.1 to vfio-fsl-mc ---"
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind 2>&1
sleep 2
echo "--- /dev/vfio ---"; ls -l /dev/vfio/
echo "--- dprc.1 driver ---"; basename $(readlink /sys/bus/fsl-mc/devices/dprc.1/driver 2>/dev/null) 2>/dev/null || echo NONE
dmesg | tail -8

# 5) DPDK 探测
echo "--- testpmd probe (DPRC=dprc.1) ---"
export DPRC=dprc.1
timeout 40 /tmp/dpdk-testpmd -l 8-11 --log-level=bus.fslmc,8 -- --total-num-mbufs=4096 -i <<EOF
show port info all
show port stats all
quit
EOF
echo "testpmd rc=$?"

# 6) 恢复
echo "--- restore ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind 2>&1
sleep 3
echo "restore 后 net: $(ls /sys/class/net/ | tr '\n' ' ')"
echo "restore 后 fsl-mc 设备数: $(ls /sys/bus/fsl-mc/devices/ | wc -l)"

# 7) 取消看门狗 + 正常重启，保证彻底回到干净状态
kill $WD 2>/dev/null
sync
echo "================ P2 END $(date) ================"
sleep 2
reboot
