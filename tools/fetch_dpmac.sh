#!/bin/bash
d=/tmp/lxref; mkdir -p $d
curl -fsSL -o $d/dpmac.h https://raw.githubusercontent.com/torvalds/linux/master/include/linux/fsl/mc/dpmac.h
curl -fsSL -o $d/dpaa2-mac.c https://raw.githubusercontent.com/torvalds/linux/master/drivers/net/ethernet/freescale/dpaa2/dpaa2-mac.c
echo "=== dpmac.h API funcs:"; grep -E '^[a-z].*dpmac_\w+\(|int dpmac|void dpmac|enum ' $d/dpmac.h | head -30
echo "=== dpaa2-mac.c speed/link ops:"; grep -nE 'dpmac_set|speed|linkstate|SPEED' $d/dpaa2-mac.c | head -20
