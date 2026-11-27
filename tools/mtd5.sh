#!/bin/sh
cat /proc/mtd
echo ===DMESG===
dmesg | grep -aiE "fspi|spi-nor|20c0000|parts"
