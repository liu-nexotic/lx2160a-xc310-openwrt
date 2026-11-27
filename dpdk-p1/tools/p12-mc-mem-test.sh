#!/bin/sh
# P12: DPDK 单次测试，重点观察 (1) MC 固件 (2) 内存分配
# 安全约束：不自动 reboot，全程清理；只动 dpni.2/dpni.3 (eth1/eth0)，不碰 eth2/eth3
LOG=/tmp/p12.log
: > $LOG
exec >>$LOG 2>&1
T=/root/dpdk-tools
echo "===== P12 $(date) ====="

echo "--- 基线 ---"
dmesg | grep -iE 'MC boot|MC firmware|fsl-mc.*error' | tail -4
free -m | head -2
grep -i HugePages_Total /proc/meminfo
$T/restool dprc list
dmesg > /tmp/p12_dmesg_pre.txt

ulimit -l unlimited 2>/dev/null
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
echo "大页分配后: $(grep -i HugePages_Total /proc/meminfo)"
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null

for m in vfio vfio_iommu_type1 vfio-fsl-mc; do
  [ -e /lib/modules/$(uname -r)/$m.ko ] && insmod /lib/modules/$(uname -r)/$m.ko 2>&1
done
echo "vfio 模块: $(lsmod | grep -c vfio)"

echo "--- 卸载 dpni.2/dpni.3 ---"
echo dpni.2 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
echo dpni.3 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
sleep 1
$T/restool dpni destroy dpni.2 2>&1
$T/restool dpni destroy dpni.3 2>&1

echo "--- 动态 DPL (dpmac.3 dpmac.4) ---"
cd /tmp
export PATH=$T:$PATH DPDMAI_COUNT=2 DPCON_COUNT=8
$T/bash $T/dynamic_dpl.sh dpmac.3 dpmac.4 2>&1 | tail -30
echo "--- dprc list ---"
$T/restool dprc list
NEW=$($T/restool dprc list 2>/dev/null | tr ' ' '\n' | grep -E '^dprc\.[0-9]+$' | grep -v '^dprc\.1$' | head -1)
echo "NEW=$NEW"

if [ -n "$NEW" ]; then
  export DPRC=$NEW
  PRE=$(wc -l < /tmp/p12_dmesg_pre.txt)
  echo "--- testpmd txonly (port0=dpmac.3, 无链路) ---"
  { echo start; sleep 3; echo "show port stats all"; sleep 1; echo "show port stats all"; echo stop; echo quit; } | \
    /tmp/dpdk-testpmd -l 8-11 -m 1024 -- --total-num-mbufs=8192 --portmask=0x1 --nb-cores=1 --txonly --txpkts=64 --tx-first > /tmp/p12.out 2>&1
  echo "rc=$?"
  grep -E "TX-packets|TX-total|Link Up|Link down|Port [0-9]+:" /tmp/p12.out | tail -12
  echo "--- 运行期间的新内核日志（MC/SMMU）---"
  tail -n +$((PRE+1)) /tmp/p12.out 2>/dev/null | head -0
  dmesg | tail -n +$((PRE+1)) | grep -iE 'fsl-mc|SMMU|Unhandled|error' | head -10
  echo "--- testpmd 内存信息 ---"
  grep -iE "memzone|phys|huge|Heap" /tmp/p12.out | head -8
fi

echo "--- 清理 ---"
killall -9 dpdk-testpmd 2>/dev/null
sleep 1
if [ -n "$NEW" ]; then
  echo $NEW > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
  sleep 1
  $T/restool dprc destroy $NEW 2>&1
fi
echo 0 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
for m in vfio-fsl-mc vfio_iommu_type1 vfio; do rmmod $m 2>/dev/null; done
echo "--- 清理后 ---"
$T/restool dprc list
grep -i HugePages_Total /proc/meminfo
echo "dpni 数量: $(ls /sys/bus/fsl-mc/devices/ | grep -c dpni)"
ip -br addr 2>/dev/null | grep -E 'eth2|eth3'
echo "===== P12 END $(date) ====="
