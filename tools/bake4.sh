#!/bin/bash
set -e
T=/mnt/c/Users/Administrator/Desktop/LX2160A/tools
cd /mnt/c/Users/Administrator/Desktop/LX2160A/firmware-v4
gunzip -c openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/v4.img
losetup -D 2>/dev/null || true
L=$(losetup -fP --show /tmp/v4.img)
mkdir -p /tmp/ro
mount ${L}p2 /tmp/ro
cp $T/02_network_xc310 /tmp/ro/etc/board.d/02_network_xc310
chmod +x /tmp/ro/etc/board.d/02_network_xc310
cp $T/96-xc310-net /tmp/ro/etc/uci-defaults/96-xc310-net
chmod +x /tmp/ro/etc/uci-defaults/96-xc310-net
cp $T/xc6proxy.sh /tmp/ro/usr/sbin/xc6proxy.sh
chmod +x /tmp/ro/usr/sbin/xc6proxy.sh
rm -f /tmp/ro/etc/board.json
grep -c 'setsid /usr/sbin/xc6proxy' /tmp/ro/etc/rc.local
ls /tmp/ro/etc/board.d/ /tmp/ro/etc/uci-defaults/ | grep xc310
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
echo BAKE4_DONE
