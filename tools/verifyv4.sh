#!/bin/bash
set -e
cd /mnt/c/Users/Administrator/Desktop/LX2160A
sha256sum -c firmware-v4/sha256sums --ignore-missing 2>/dev/null || true
gunzip -c firmware-v4/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz > /tmp/v4check.img
echo CHECK_IMG_SHA:
sha256sum /tmp/v4check.img | grep -q 10502ff552fe8b1c42d934cd57777522b323c11cd70f53360b0e3c887dd22b2b && echo SHA-OK
L=$(losetup -fP --show /tmp/v4check.img)
mkdir -p /tmp/c1 /tmp/c2
mount ${L}p1 /tmp/c1; mount ${L}p2 /tmp/c2
echo ===OVS-RESIDUE===
grep -rl openvswitch /tmp/c2/etc /tmp/c2/usr /tmp/c2/lib/apk 2>/dev/null | head || echo NONE
ls /tmp/c2/lib/modules/6.18.55/ | grep -i openvswitch || echo NO-KO
echo ===XC310-NET===
ls /tmp/c2/etc/uci-defaults/ | grep xc310
echo ===ESP===
md5sum /tmp/c1/efi/openwrt/dtb/fsl-lx2160a-rdb.dtb
head -c2 /tmp/c1/efi/openwrt/vmlinux; echo
grep -o 'console=ttyAMA0,115200' /tmp/c1/efi/openwrt/grub.cfg | head -1
umount /tmp/c1 /tmp/c2; losetup -d $L; rm -f /tmp/v4check.img /tmp/v4.img
echo VERIFY_DONE
