#!/bin/bash
set -e
cd /mnt/c/Users/Administrator/Desktop/LX2160A/firmware-v4
gunzip -c openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/v4.img
losetup -D 2>/dev/null || true
L=$(losetup -fP --show /tmp/v4.img)
mkdir -p /tmp/ro
mount ${L}p2 /tmp/ro
echo ===BASE-FILES-LINE===
grep -n openvswitch /tmp/ro/lib/apk/packages/base-files.list
echo ===KEEPD===
cat /tmp/ro/lib/upgrade/keep.d/openvswitch-common 2>/dev/null
sed -i '/openvswitch/d' /tmp/ro/lib/apk/packages/base-files.list
rm -f /tmp/ro/lib/upgrade/keep.d/openvswitch-common /tmp/ro/lib/upgrade/keep.d/openvswitch
sync
umount /tmp/ro
losetup -d $L
gzip -9 -c /tmp/v4.img > openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
IMG_SHA=$(sha256sum /tmp/v4.img | cut -d' ' -f1)
GZ_SHA=$(sha256sum openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz | cut -d' ' -f1)
INIT_SHA=$(sha256sum openwrt-armsr-armv8-generic-initramfs-kernel.bin | cut -d' ' -f1)
printf '%s *openwrt-armsr-armv8-generic-ext4-combined-efi.img\n%s *openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz\n%s *openwrt-armsr-armv8-generic-initramfs-kernel.bin\n' "$IMG_SHA" "$GZ_SHA" "$INIT_SHA" > sha256sums
rm -f /tmp/v4.img
cat sha256sums
echo REPACK_DONE
