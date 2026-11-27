#!/bin/sh
echo "=== dpaa2 IRQs (n1 cpus) ==="
ip netns exec n1 cat /proc/interrupts | grep -aiE "dprc|dpni|eth2|eth3" | awk '{print $1, $NF}' | head -20
echo "=== ethtool -S eth2 queues ==="
ip netns exec n1 ethtool -S eth2 2>&1 | head -25
echo "=== mc objects (sysfs) ==="
ls /sys/bus/fsl-mc/devices/ 2>/dev/null | head
find /sys/devices/soc -name "fsl,mc*portals*" -maxdepth 4 2>/dev/null | head -2
echo SCAN_DONE
