#!/bin/sh
LOG=/root/p2h.log
exec >>$LOG 2>&1
echo "============ P2H $(date) ============"
ulimit -l unlimited 2>/dev/null
(sleep 230; echo WATCHDOG >>$LOG; reboot -f) & WD=$!
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do grep -q "^$m " /proc/modules || insmod /lib/modules/6.18.55/$m.ko; done
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
grep -E "HugePages_Total|HugePages_Free" /proc/meminfo
dmesg -c >/dev/null 2>&1

echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind 2>&1
sleep 2
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind 2>&1
sleep 3
export DPRC=dprc.1

echo "--- testpmd (hugepages, 1G) ---"
timeout 60 /tmp/dpdk-testpmd -l 8-11 -m 1024 --iova-mode=va -- --total-num-mbufs=8192 -i <<EOF
show port info all
show port stats all
quit
EOF
echo "testpmd rc=$?"

echo "--- dmesg faults ---"; dmesg | grep -E "context fault|smmu" | tail -5

echo "--- restore ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind 2>&1
sleep 3
echo "restore: $(ls /sys/bus/fsl-mc/devices/ | wc -l) dev, net: $(ls /sys/class/net/ | tr '\n' ' ')"
kill $WD 2>/dev/null
echo "============ P2H END $(date) ============"
sleep 2; reboot
