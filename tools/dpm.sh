#!/bin/sh
P=/proc/device-tree/soc/fsl-mc@80c000000/dpmacs
ls $P/dpmac@5
hexdump -C $P/dpmac@5/fixed-link/speed
cat $P/dpmac@5/phy-connection-type; echo
ls $P/dpmac@6
hexdump -C $P/dpmac@6/fixed-link/speed
cat $P/dpmac@6/phy-connection-type; echo
echo ==M3==
cat $P/dpmac@3/phy-connection-type; echo
hexdump -C $P/dpmac@3/fixed-link/speed
