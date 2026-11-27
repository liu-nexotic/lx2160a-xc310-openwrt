#!/bin/sh
ls /sys/bus/platform/devices/ | grep -iE "spi|fspi|20c0000"
D=$(ls -d /sys/devices/platform/soc/20c0000.spi 2>/dev/null || ls -d /sys/devices/soc*/*20c* 2>/dev/null || echo no-dev)
echo DEV=$D
if [ -d "$D/driver" ]; then echo BOUND: $(readlink $D/driver); else echo NO_DRIVER; fi
cat $D/of_node/compatible 2>/dev/null | tr "\0" " "
echo
lsmod | grep -i spi
echo DONE_X
