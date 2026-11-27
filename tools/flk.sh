#!/bin/sh
P=/proc/device-tree/soc/fsl-mc@80c000000/dpmacs
echo ==M5_full==
hexdump -v -e "4/4 \"%08x \" 1\"\n\"" $P/dpmac@5/fixed-link
echo ==M6_full==
hexdump -v -e "4/4 \"%08x \" 1\"\n\"" $P/dpmac@6/fixed-link
echo ==speed_sysfs==
ip netns exec n1 cat /sys/class/net/eth2/speed
ip netns exec n2 cat /sys/class/net/eth3/speed
