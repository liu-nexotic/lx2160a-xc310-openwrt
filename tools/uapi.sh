#!/bin/sh
MAJ=$(grep -E "^10 " /proc/devices | awk "{print \$1}" | head -1)
grep -E "misc|fsl" /proc/devices | head -4
MAJOR=$(awk "/fsl-mc/ {print \$1}" /proc/devices)
[ -z "$MAJOR" ] && MAJOR=10
mknod /tmp/fslmc c $MAJOR 61 2>/dev/null || mdev -s 2>/dev/null
ls -la /dev/fsl-mc 2>/dev/null || echo NODE_MISSING
# restool probes /dev/fsl-mc; if missing try uapi load via module name
find /sys/bus -name "fsl-mc" -maxdepth 3 2>/dev/null | head -3
