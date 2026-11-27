#!/bin/sh
# P13: 对照实验 —— 找 DPDK 32 包卡死的干扰源
# A) 19.11 单队列  B) 19.11 四队列  C) 20.11 单队列
LOG=/tmp/p13.log
: > $LOG
exec >>$LOG 2>&1
T=/root/dpdk-tools
echo "===== P13 $(date) ====="

ulimit -l unlimited 2>/dev/null
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do
  [ -e /lib/modules/$(uname -r)/$m.ko ] && insmod /lib/modules/$(uname -r)/$m.ko 2>&1
done

echo dpni.2 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
echo dpni.3 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
sleep 1
$T/restool dpni destroy dpni.2 2>&1
$T/restool dpni destroy dpni.3 2>&1

cd /tmp
export PATH=$T:$PATH DPDMAI_COUNT=2 DPCON_COUNT=8
$T/bash $T/dynamic_dpl.sh dpmac.3 dpmac.4 > /tmp/p13_dpl.log 2>&1
NEW=$($T/restool dprc list 2>/dev/null | tr ' ' '\n' | grep -E '^dprc\.[0-9]+$' | grep -v '^dprc\.1$' | head -1)
echo "NEW=$NEW  (dpl tail:)"; tail -4 /tmp/p13_dpl.log
export DPRC=$NEW

run() { # name binary extra_args
  NAME=$1; BIN=$2; shift 2
  echo "########## $NAME ##########"
  { echo start; sleep 3; echo "show port stats all"; sleep 1; echo "show port stats all"; echo stop; echo quit; } | \
    $BIN -l 8-12 -m 1024 -- --total-num-mbufs=8192 --portmask=0x1 --txpkts=64 --tx-first "$@" > /tmp/p13_$NAME.out 2>&1
  grep -E "TX-packets|nb_txq|configuring|Queue" /tmp/p13_$NAME.out | tail -4
  grep -E "conf_mode|conf_disable|options=" /tmp/p13_$NAME.out | head -4
}

run a_19_1q /tmp/dpdk-testpmd-19 --nb-cores=1
run b_19_4q /tmp/dpdk-testpmd-19 --nb-cores=4 --txq=4 --rxq=4
run c_20_1q /tmp/dpdk-testpmd-20 --nb-cores=1

echo "########## 清理 ##########"
killall -9 dpdk-testpmd 2>/dev/null
sleep 1
echo $NEW > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
$T/restool dprc destroy $NEW 2>&1
umount /dev/hugepages 2>/dev/null
echo 0 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages 2>/dev/null
for m in vfio-fsl-mc vfio_iommu_type1 vfio; do rmmod $m 2>/dev/null; done
echo "--- 清理后 ---"; $T/restool dprc list; grep -i HugePages_Total /proc/meminfo; lsmod | grep -c vfio
ip -br addr | grep -E 'eth2|eth3'
echo "===== P13 END $(date) ====="
