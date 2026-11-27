#!/bin/sh
head -40 /bin/board_detect
echo ===BOARDNAME===
cat /tmp/sysinfo/board_name 2>/dev/null
