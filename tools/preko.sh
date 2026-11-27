#!/bin/bash
set -e
KO=/mnt/c/Users/Administrator/Desktop/LX2160A/tools/openvswitch.ko
umount /tmp/ro 2>/dev/null || true
losetup -D 2>/dev/null || true
partprobe /dev/sde 2>/dev/null || true
sleep 1
lsblk /dev/sde -o NAME,SIZE,FSTYPE
mkdir -p /tmp/ro
mount /dev/sde2 /tmp/ro
cp $KO /tmp/ro/lib/modules/6.18.55/openvswitch.ko
depmod -b /tmp/ro 6.18.55
sed -i 's|insmod openvswitch 2>/dev/null|modprobe openvswitch 2>/dev/null|' /tmp/ro/etc/init.d/openvswitch-lite
grep -n openvswitch /tmp/ro/etc/init.d/openvswitch-lite
ls -l /tmp/ro/lib/modules/6.18.55/openvswitch.ko
grep -c openvswitch /tmp/ro/lib/modules/6.18.55/modules.dep.bin || true
sync
umount /tmp/ro
echo PREP_DONE
