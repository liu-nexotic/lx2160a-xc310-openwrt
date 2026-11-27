#!/bin/sh
# deploy-itb-phy2.sh —— 板上执行：部署 ITB v2（mac@5/6 = PHY 型 + AN off）
# 前置：itb_phy2.dtb 与 /root/mtdwr 已就位（传输方法见 serial-transfer.md）
# 部署后需【冷启动】（断电重上电）——热重启不重置 MC，会复现 10-11 上午的假死！
set -e
DTB=${1:-/root/itb_phy2.dtb}
[ -x /root/mtdwr ] || { echo "缺 /root/mtdwr"; exit 1; }
[ -f "$DTB" ] || { echo "缺 $DTB"; exit 1; }
EXPECT=$(md5sum "$DTB" | cut -d' ' -f1)
echo "ITB md5: $EXPECT"
/root/mtdwr /dev/mtd0 0xE00000 "$DTB"
GOT=$(dd if=/dev/mtd0ro bs=1 skip=14680064 count=$(stat -c%s "$DTB") 2>/dev/null | md5sum | cut -d' ' -f1)
[ "$GOT" = "$EXPECT" ] && echo "VERIFY OK —— 请断电冷启动，然后确认 grub 走 25gtest DTB 入口" || { echo "VERIFY FAIL! 立即重刷"; exit 1; }
