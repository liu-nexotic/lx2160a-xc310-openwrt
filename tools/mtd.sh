#!/bin/sh
echo "==MTD=="
cat /proc/mtd
echo "==root dev=="
mount | grep -E "overlay|/dev/root|ubi" | head -3
df -h /overlay 2>/dev/null | tail -1
echo "==read mtd0 verify=="
dd if=/dev/mtd0ro 2>/dev/null bs=64k count=1 2>/dev/null | hexdump -C | head -2 || dd if=/dev/mtd0 bs=64k count=1 | hexdump -C | head -2
