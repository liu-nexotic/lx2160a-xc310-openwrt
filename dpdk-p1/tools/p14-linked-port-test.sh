#!/bin/sh
# P14: 在确定有链路的 eth3 (dpmac.6) 上用 DPDK txonly 发流，PC 侧计数判断是否真卡 32 包
# 全程自主：解绑 eth3 -> DPDK -> 测试 -> 清理 -> 重启恢复
LOG=/root/p14.log
: > $LOG
exec >>$LOG 2>&1
T=/root/dpdk-tools
echo "===== P14 $(date) ====="

ulimit -l unlimited 2>/dev/null
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do
  [ -e /lib/modules/$(uname -r)/$m.ko ] && insmod /lib/modules/$(uname -r)/$m.ko 2>&1
done
echo "大页: $(grep -i HugePages_Total /proc/meminfo)"

echo "--- 解绑 eth3 (dpni.0) 前记录 ---"
ip -br addr show eth3 2>&1
echo dpni.0 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
sleep 1
$T/restool dpni destroy dpni.0 2>&1

echo "--- 动态 DPL on dpmac.6 (eth3 的 MAC) ---"
cd /tmp
export PATH=$T:$PATH DPDMAI_COUNT=2 DPCON_COUNT=8
$T/bash $T/dynamic_dpl.sh dpmac.6 > /tmp/p14_dpl.log 2>&1
tail -12 /tmp/p14_dpl.log
NEW=$($T/restool dprc list 2>/dev/null | tr ' ' '\n' | grep -E '^dprc\.[0-9]+$' | grep -v '^dprc\.1$' | head -1)
echo "NEW=$NEW"

echo "--- testpmd txonly (eth3 链路, 对端 PC) ---"
{ echo start; sleep 3; echo "show port stats all"; sleep 1; echo "show port stats all"; echo stop; echo quit; } | \
  /tmp/dpdk-testpmd-19 -l 8-11 -m 1024 -- --total-num-mbufs=8192 --portmask=0x1 --nb-cores=1 --txonly --txpkts=64 --tx-first > /tmp/p14.out 2>&1
echo "rc=$?"
grep -E "TX-packets|Link Up|Port [0-9]+:" /tmp/p14.out | tail -6

echo "--- 清理 ---"
killall -9 dpdk-testpmd 2>/dev/null
sleep 1
if [ -n "$NEW" ]; then
  echo $NEW > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
  sleep 1
  $T/restool dprc destroy $NEW 2>&1
fi
umount /dev/hugepages 2>/dev/null
echo 0 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages 2>/dev/null
for m in vfio-fsl-mc vfio_iommu_type1 vfio; do rmmod $m 2>/dev/null; done
echo "清理后: $($T/restool dprc list | tr '\n' ' ')"
echo "===== P14 结束，准备重启恢复 eth3 ====="
sync
sleep 2
reboot
