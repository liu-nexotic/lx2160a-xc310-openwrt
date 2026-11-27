#!/bin/sh
# assemble-v6.sh —— 在拿到板子上的 /tmp/xdprelay 之后执行
# 1) 注入 XDP 工具到 rootfs 树  2) 重打 rootfs tar  3) 修补 ext4 整盘镜像
# 4) 生成 firmware-v6 归档 + sha256sums
set -e
STAGE=/tmp/opencode/fw-v6
IMG=$STAGE/openwrt-armsr-armv8-generic-ext4-combined-efi.img
ROOTFS_TGZ=$STAGE/openwrt-armsr-armv8-generic-rootfs.tar.gz
DESTDIR="/mnt/123/F/个人备份/LX2160A/firmware-v6"
OFFSET=$((262656*512))
PW="${BOARD_PASS:?请设置环境变量 BOARD_PASS}"

cd $STAGE
[ -f xdp-tools/xdprelay ] || { echo "缺少 xdp-tools/xdprelay"; exit 1; }
SZ=$(stat -c %s xdp-tools/xdprelay)
[ "$SZ" = "278920" ] || echo "警告: xdprelay 大小 $SZ != 278920"

# ---- 1. rootfs 树 ----
install -m 755 xdp-tools/xdprelay rootfs/usr/bin/xdprelay
mkdir -p rootfs/root/xdp-tools
cp xdp-tools/xdp-on.sh xdp-tools/xdp-off.sh xdp-tools/README.md rootfs/root/xdp-tools/
chmod 755 rootfs/root/xdp-tools/*.sh

# ---- 2. 重打 tar（保持 root 属主）----
tar --owner=0 --group=0 --numeric-owner -czf openwrt-armsr-armv8-generic-rootfs-v6.tar.gz -C rootfs .
echo "rootfs tar: $(stat -c %s openwrt-armsr-armv8-generic-rootfs-v6.tar.gz) bytes"

# ---- 3. 修补整盘镜像 ----
echo "$PW" | sudo -S losetup -D 2>/dev/null || true
LOOP=$(echo "$PW" | sudo -S losetup -f --show -o $OFFSET $IMG 2>/dev/null)
echo "loop=$LOOP"
echo "$PW" | sudo -S mkdir -p $STAGE/mnt 2>/dev/null
echo "$PW" | sudo -S mount $LOOP $STAGE/mnt
echo "$PW" | sudo -S install -m 755 xdp-tools/xdprelay $STAGE/mnt/usr/bin/xdprelay
echo "$PW" | sudo -S mkdir -p $STAGE/mnt/root/xdp-tools
echo "$PW" | sudo -S cp -f xdp-tools/xdp-on.sh xdp-tools/xdp-off.sh xdp-tools/README.md $STAGE/mnt/root/xdp-tools/
echo "$PW" | sudo -S chmod 755 $STAGE/mnt/root/xdp-tools/xdp-on.sh $STAGE/mnt/root/xdp-tools/xdp-off.sh
echo "$PW" | sudo -S sync
echo "--- 镜像内确认 ---"
echo "$PW" | sudo -S ls -l $STAGE/mnt/usr/bin/xdprelay $STAGE/mnt/root/xdp-tools/
echo "$PW" | sudo -S umount $STAGE/mnt
echo "--- e2fsck 校验 ---"
echo "$PW" | sudo -S e2fsck -fn $LOOP 2>&1 | tail -4 || true
echo "$PW" | sudo -S losetup -d $LOOP

# ---- 4. 重新压缩镜像 ----
time gzip -6 -c $IMG > openwrt-armsr-armv8-generic-ext4-combined-efi-v6.img.gz
echo "img.gz: $(stat -c %s openwrt-armsr-armv8-generic-ext4-combined-efi-v6.img.gz) bytes"

# ---- 5. 组装发布目录 ----
mkdir -p "$DESTDIR/xdp-tools"
cp openwrt-armsr-armv8-generic-ext4-combined-efi-v6.img.gz "$DESTDIR/"
cp openwrt-armsr-armv8-generic-rootfs-v6.tar.gz "$DESTDIR/"
cp xdp-tools/xdprelay xdp-tools/xdp-on.sh xdp-tools/xdp-off.sh xdp-tools/README.md "$DESTDIR/xdp-tools/"
cp README.md "$DESTDIR/"
cd "$DESTDIR"
sha256sum * xdp-tools/* 2>/dev/null | grep -v sha256sums > sha256sums
ls -lh "$DESTDIR"; echo "--- sha256 ---"; cat sha256sums
