#!/bin/sh
LOG=/root/dpdk-logs/p11.log
mkdir -p /root/dpdk-logs
exec >>$LOG 2>&1
echo "===== P11 $(date) ====="
T=/root/dpdk-tools
ulimit -l unlimited 2>/dev/null
(sleep 300; echo WATCHDOG >>$LOG; reboot -f) & WD=$!
rmmod vfio-fsl-mc vfio_iommu_type1 vfio 2>/dev/null
insmod /lib/modules/$(uname -r)/vfio.ko 2>&1
insmod /lib/modules/$(uname -r)/vfio_iommu_type1.ko 2>&1
insmod /lib/modules/$(uname -r)/vfio-fsl-mc.ko 2>&1
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
echo "--- unbind/destroy dpni.2 dpni.3 ---"
echo dpni.2 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
echo dpni.3 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind 2>&1
sleep 1
$T/restool dpni destroy dpni.2 2>&1
$T/restool dpni destroy dpni.3 2>&1
echo "--- dynamic dpl (dpmac.3 dpmac.4) ---"
cd /tmp
export PATH=$T:$PATH
export DPDMAI_COUNT=2
export DPCON_COUNT=8
$T/bash $T/dynamic_dpl.sh dpmac.3 dpmac.4 2>&1 | tail -25
echo "--- dprc list ---"
$T/restool dprc list 2>&1
NEW=$($T/restool dprc list 2>/dev/null | tr ' ' '\n' | grep -E '^dprc\.[0-9]+$' | grep -v '^dprc\.1$' | head -1)
echo "NEW=$NEW"
if [ -n "$NEW" ]; then
  dmesg -c >/dev/null 2>&1
  export DPRC=$NEW
  echo "--- testpmd on $DPRC ---"
  { echo start; sleep 5; echo "show port stats all"; sleep 7; echo "show port stats all"; echo stop; echo quit; } | \
    $T/dpdk-testpmd -l 8-11 -m 1024 -- --total-num-mbufs=16384 --portmask=0x3 --nb-cores=2 --tx-first --txpkts=64 \
    > /root/dpdk-logs/p11.out 2>&1
  echo "rc=$?"
  grep -E "RX-packets|TX-packets|Link Up|Port [0-9]+:" /root/dpdk-logs/p11.out | tail -14
  echo "faults: $(dmesg | grep -c 'Unhandled context fault')"
else
  echo "NO NEW DPRC"; tail -25 /tmp/dynamic_dpl_logs 2>/dev/null
fi
echo "===== P11 END $(date) ====="
sync; sleep 2; reboot
