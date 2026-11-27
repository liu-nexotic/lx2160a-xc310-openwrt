#!/bin/sh
cat /sys/kernel/debug/devices_deferred 2>/dev/null | head -15
echo ===CLOCK_NODE===
ls /proc/device-tree/ | grep -iE "clock"
cat /proc/device-tree/soc/flexspi@20c0000/clocks | hexdump -C 2>/dev/null | head -1
