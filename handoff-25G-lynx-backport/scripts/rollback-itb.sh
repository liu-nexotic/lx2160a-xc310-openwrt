#!/bin/sh
# rollback-itb.sh —— 板上执行：ITB 回退到已知良好态（mac@5/6=FIXED XFI，即 itb_fixed）
# 用于 25G 实验把链路玩挂时的快速恢复。回退后必须【冷启动】。
set -e
DTB=${1:-/root/itb_fixed_rollback.dtb}
[ -x /root/mtdwr ] || { echo "缺 /root/mtdwr"; exit 1; }
[ -f "$DTB" ] || { echo "缺 $DTB（从 handoff/board/itb_fixed_rollback.dtb 传入）"; exit 1; }
EXPECT=$(md5sum "$DTB" | cut -d' ' -f1)
echo "rollback ITB md5: $EXPECT"
/root/mtdwr /dev/mtd0 0xE00000 "$DTB"
GOT=$(dd if=/dev/mtd0ro bs=1 skip=14680064 count=$(stat -c%s "$DTB") 2>/dev/null | md5sum | cut -d' ' -f1)
[ "$GOT" = "$EXPECT" ] && echo "VERIFY OK —— 断电冷启动即恢复生产态（grub 选 orig-fixed10g 入口）" || { echo "VERIFY FAIL"; exit 1; }
