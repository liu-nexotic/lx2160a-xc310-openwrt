#!/bin/bash
set -e
R=/tmp/ro
sed -i '/openvswitch/d' $R/lib/apk/db/triggers
grep -c openvswitch $R/lib/apk/db/triggers || true
sync
umount /tmp/esp /tmp/ro
losetup -d /dev/loop0 2>/dev/null || losetup -D
OUT=/mnt/c/Users/Administrator/Desktop/LX2160A/firmware-v4
mkdir -p $OUT
gzip -9 -c /tmp/v4.img > $OUT/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
cp /mnt/c/Users/Administrator/Desktop/LX2160A/firmware-v3/openwrt-armsr-armv8-generic-initramfs-kernel.bin $OUT/
IMG_SHA=$(sha256sum /tmp/v4.img | cut -d' ' -f1)
GZ_SHA=$(sha256sum $OUT/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz | cut -d' ' -f1)
INIT_SHA=$(sha256sum $OUT/openwrt-armsr-armv8-generic-initramfs-kernel.bin | cut -d' ' -f1)
cat > $OUT/sha256sums <<EOF
$IMG_SHA *openwrt-armsr-armv8-generic-ext4-combined-efi.img
$GZ_SHA *openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
$INIT_SHA *openwrt-armsr-armv8-generic-initramfs-kernel.bin
EOF
echo PKG_DONE
ls -l $OUT
cat $OUT/sha256sums
