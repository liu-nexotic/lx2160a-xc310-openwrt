#!/bin/sh
LOG=/root/p2d.log
exec >>$LOG 2>&1
echo "============ P2D $(date) ============"
ulimit -l unlimited 2>/dev/null
(sleep 200; echo WATCHDOG >>$LOG; reboot -f) & WD=$!
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do grep -q "^$m " /proc/modules || insmod /lib/modules/6.18.55/$m.ko; done
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null

echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind 2>&1
sleep 2
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind 2>&1
sleep 3
export DPRC=dprc.1

echo "--- variant A: -m 8 (single 2M page) ---"
timeout 30 /tmp/dpdk-testpmd -l 8-11 -m 8 -- --total-num-mbufs=1024 -i <<EOF 2>&1 | grep -E "VFIO|DMA|dpaa2|No probed|probed|port |Segmentation|error" | head -20
show port info all
quit
EOF

echo "--- variant B: --no-huge -m 64 ---"
timeout 30 /tmp/dpdk-testpmd -l 8-11 --no-huge -m 64 -- --total-num-mbufs=1024 -i <<EOF 2>&1 | grep -E "VFIO|DMA|dpaa2|No probed|probed|port |Segmentation|error" | head -20
show port info all
quit
EOF

echo "--- dmesg iommu ---"; dmesg | grep -iE "smmu|iommu|vfio" | tail -10

echo "--- restore ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind 2>&1
sleep 3
echo "restore: $(ls /sys/bus/fsl-mc/devices/ | wc -l) devices, net: $(ls /sys/class/net/ | tr '\n' ' ')"
kill $WD 2>/dev/null
echo "============ P2D END $(date) ============"
sleep 2; reboot
