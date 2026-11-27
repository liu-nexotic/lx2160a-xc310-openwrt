#!/bin/sh
LOG=/root/p2e.log
exec >>$LOG 2>&1
echo "============ P2E $(date) ============"
ulimit -l unlimited 2>/dev/null
(sleep 220; echo WATCHDOG >>$LOG; reboot -f) & WD=$!
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do grep -q "^$m " /proc/modules || insmod /lib/modules/6.18.55/$m.ko; done
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null
echo "== pre-bind dmesg mark =="; dmesg -c >/dev/null 2>&1; echo MARK1 > /dev/kmsg 2>/dev/null

echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind 2>&1
sleep 2
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind 2>&1
sleep 3
echo "--- dmesg after bind ---"; dmesg | tail -5
export DPRC=dprc.1

echo "--- A: base-virtaddr=0x20000000 -m 8 ---"
timeout 25 /tmp/dpdk-testpmd -l 8-11 --base-virtaddr=0x20000000 -m 8 -- --total-num-mbufs=1024 -i <<EOF 2>&1 | grep -E "Unable to VFIO|DMA map|No probed|Probed|port [0-9]|Segmentation" | head -10
show port info all
quit
EOF
echo "--- dmesg A ---"; dmesg | grep -cE "Unhandled context fault"

echo "--- B: no-huge base-virtaddr=0x20000000 -m 64 ---"
timeout 25 /tmp/dpdk-testpmd -l 8-11 --no-huge --base-virtaddr=0x20000000 -m 64 -- --total-num-mbufs=1024 -i <<EOF 2>&1 | grep -E "Unable to VFIO|DMA map|No probed|Probed|port [0-9]|Segmentation" | head -10
show port info all
quit
EOF
echo "--- dmesg B ---"; dmesg | grep -cE "Unhandled context fault"; dmesg | grep -E "context fault" | tail -3

echo "--- restore ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind 2>&1
sleep 3
echo "restore: $(ls /sys/bus/fsl-mc/devices/ | wc -l) dev, net: $(ls /sys/class/net/ | tr '\n' ' ')"
kill $WD 2>/dev/null
echo "============ P2E END $(date) ============"
sleep 2; reboot
