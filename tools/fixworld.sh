#!/bin/bash
set -e
cd /mnt/c/Users/Administrator/Desktop/LX2160A
gunzip -c firmware-v4/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/v4.img
L=$(losetup -fP --show /tmp/v4.img)
mkdir -p /tmp/ro
mount ${L}p2 /tmp/ro
sed -i '/^openvswitch/d' /tmp/ro/etc/apk/world
grep -c openvswitch /tmp/ro/etc/apk/world || echo WORLD-CLEAN
rm -f /tmp/ro/lib/apk/packages/openvswitch*.list /tmp/ro/lib/apk/packages/openvswitch*.conffiles*
sync
umount /tmp/ro
losetup -d $L
gzip -9 -c /tmp/v4.img > firmware-v4/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
IMG_SHA=$(sha256sum /tmp/v4.img | cut -d' ' -f1)
GZ_SHA=$(sha256sum firmware-v4/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz | cut -d' ' -f1)
INIT_SHA=$(sha256sum firmware-v4/openwrt-armsr-armv8-generic-initramfs-kernel.bin | cut -d' ' -f1)
cat > firmware-v4/sha256sums <<EOF
$IMG_SHA *openwrt-armsr-armv8-generic-ext4-combined-efi.img
$GZ_SHA *openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
$INIT_SHA *openwrt-armsr-armv8-generic-initramfs-kernel.bin
EOF
rm -f /tmp/v4.img
echo FINAL_IMG=$IMG_SHA
grep -rn openvswitch /dev/null 2>/dev/null || true
ls -l firmware-v4/
cat firmware-v4/sha256sums
