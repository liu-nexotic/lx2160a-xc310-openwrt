#!/bin/bash
set -e
cd /mnt/c/Users/Administrator/Desktop/LX2160A/firmware-v4
gunzip -c openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/v4.img
losetup -D 2>/dev/null || true
L=$(losetup -fP --show /tmp/v4.img)
mkdir -p /tmp/ro
mount ${L}p2 /tmp/ro
sed -i "s/del network.lan.device/set network.lan.device='eth3'/; s/^add_list network.lan.device='eth3'$//" /tmp/ro/etc/uci-defaults/96-xc310-net
cat /tmp/ro/etc/uci-defaults/96-xc310-net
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
echo IMG_FIXED
