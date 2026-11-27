#!/bin/sh
P=/proc/device-tree/soc/fsl-mc@80c000000/dpmacs
hexdump -C $P/dpmac@5/fixed-link
echo ==M3==
hexdump -C $P/dpmac@3/fixed-link
echo ==dpaa2-mac-dbgfs==
find /sys/kernel/debug -maxdepth 2 -iname "*dpaa2*" -o -maxdepth 2 -iname "*dpmac*"
ls /sys/kernel/debug/ | grep -i dpaa
