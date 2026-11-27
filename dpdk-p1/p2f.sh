#!/bin/sh
LOG=/root/p2f.log
exec >>$LOG 2>&1
echo "============ P2F $(date) ============"
ulimit -l unlimited 2>/dev/null
(sleep 230; echo WATCHDOG >>$LOG; reboot -f) & WD=$!
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do grep -q "^$m " /proc/modules || insmod /lib/modules/6.18.55/$m.ko; done
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
dmesg -c >/dev/null 2>&1

echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind 2>&1
sleep 2
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind 2>&1
sleep 3
export DPRC=dprc.1

echo "--- testpmd (no-huge, full output) ---"
timeout 45 /tmp/dpdk-testpmd -l 8-11 --no-huge -m 512 -- --total-num-mbufs=8192 -i <<EOF
show port info all
show port stats all
quit
EOF
echo "testpmd rc=$?"

echo "--- dmesg faults ---"; dmesg | grep -E "context fault|VFIO|vfio" | tail -6

echo "--- restore ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind 2>&1
sleep 3
echo "restore: $(ls /sys/bus/fsl-mc/devices/ | wc -l) dev, net: $(ls /sys/class/net/ | tr '\n' ' ')"
kill $WD 2>/dev/null
echo "============ P2F END $(date) ============"
sleep 2; reboot
