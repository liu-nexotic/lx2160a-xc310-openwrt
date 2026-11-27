#!/bin/sh
LOG=/root/p2c.log
exec >>$LOG 2>&1
echo "============ P2C $(date) ============"
ulimit -l unlimited 2>/dev/null || ulimit -l 8388608
echo "ulimit -l=$(ulimit -l)"
(sleep 220; echo "WATCHDOG" >>$LOG; reboot -f) & WD=$!

echo "--- modules ---"
for m in vfio vfio_iommu_type1 vfio-fsl-mc; do
  grep -q "^$m " /proc/modules || insmod /lib/modules/6.18.55/$m.ko 2>&1
done
lsmod | grep vfio
echo "--- /dev/vfio ---"; ls -l /dev/vfio/ 2>&1
echo "--- container node ---"
[ -e /dev/vfio/vfio ] && echo "EXISTS $(ls -l /dev/vfio/vfio)" || echo "MISSING"
head -c0 /dev/vfio/vfio 2>&1 && echo "READABLE" || echo "OPEN-FAIL"

echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mkdir -p /dev/hugepages; mount -t hugetlbfs nodev /dev/hugepages 2>/dev/null

echo "--- unbind dprc.1 ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind 2>&1
sleep 2
echo "devices: $(ls /sys/bus/fsl-mc/devices/ | wc -l)"

echo "--- bind vfio-fsl-mc ---"
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind 2>&1
sleep 3
echo "dprc.1 driver: $(basename $(readlink /sys/bus/fsl-mc/devices/dprc.1/driver 2>/dev/null) 2>/dev/null)"
echo "--- devices after bind: $(ls /sys/bus/fsl-mc/devices/ | wc -l) ---"
ls /sys/bus/fsl-mc/devices/
echo "--- dprc.1 dir ---"
ls /sys/bus/fsl-mc/devices/dprc.1/
echo "--- /dev/vfio ---"; ls -l /dev/vfio/
echo "--- dmesg tail ---"; dmesg | tail -30

echo "--- testpmd ---"
export DPRC=dprc.1
timeout 40 /tmp/dpdk-testpmd -l 8-11 --log-level=bus.fslmc,8 --log-level=pmd.net.dpaa2,8 -- --total-num-mbufs=4096 -i <<EOF
show port info all
quit
EOF
echo "testpmd rc=$?"

echo "--- restore ---"
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind 2>&1
sleep 1
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override 2>&1
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind 2>&1
sleep 3
echo "restore devices: $(ls /sys/bus/fsl-mc/devices/ | wc -l), net: $(ls /sys/class/net/ | tr '\n' ' ')"
kill $WD 2>/dev/null
echo "============ P2C END $(date) ============"
sleep 2; reboot
