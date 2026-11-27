#!/bin/sh
cat /proc/mtd
ls -la /dev/mtd* 2>/dev/null
dmesg | grep -aiE "fspi|spi-nor|m25p|marconix" | tail -8
