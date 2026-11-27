#!/bin/bash
set -e
cd /mnt/c/Users/Administrator/Desktop/LX2160A
gunzip -c firmware-v3/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/v4.img
L=$(losetup -fP --show /tmp/v4.img)
echo LOOP=$L
mkdir -p /tmp/ro /tmp/esp
mount ${L}p2 /tmp/ro
mount ${L}p1 /tmp/esp
echo ===OVS-FILES===
ls /tmp/ro/etc/init.d/ | grep -i -E 'ovs|openv' || true
ls /tmp/ro/etc/rc.d/ | grep -i -E 'ovs|openv' || true
ls /tmp/ro/lib/modules/6.18.55/ | grep -i openvswitch || true
echo ===APK-INSTALLED===
grep -i openvswitch /tmp/ro/lib/apk/installed 2>/dev/null | head -3 || ls /tmp/ro/lib/apk.db 2>/dev/null
echo ===BOARD.D===
ls /tmp/ro/etc/board.d/
echo ===NETWORK===
cat /tmp/ro/etc/config/network 2>/dev/null | head -40
echo ===UCI-DEFAULTS===
ls /tmp/ro/etc/uci-defaults/ | grep -i xc310 || echo NO-95-xc310
