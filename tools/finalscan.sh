#!/bin/bash
cd /mnt/c/Users/Administrator/Desktop/LX2160A/firmware-v4
grep img.gz sha256sums | sha256sum -c
ls -l /dev/loop-control /dev/loop0 2>&1
gunzip -c openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/vv.img
losetup -D 2>/dev/null || true
L=$(losetup -fP --show /tmp/vv.img)
echo LOOP=$L
mkdir -p /tmp/v2
mount ${L}p2 /tmp/v2
echo ===RESIDUE===
grep -rl openvswitch /tmp/v2/etc /tmp/v2/lib /tmp/v2/usr 2>/dev/null | head -5
echo ===END===
umount /tmp/v2
losetup -d $L
rm -f /tmp/vv.img
echo FINAL_SCAN_DONE
