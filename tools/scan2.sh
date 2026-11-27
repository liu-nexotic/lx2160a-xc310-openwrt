#!/bin/sh
echo "=== netns eth2 ethtool full ==="
ip netns exec n1 ethtool eth2 2>&1 | grep -iE "Speed|duplex|link|port|auto"
echo "=== dpaa2 debugfs ==="
mount -t debugfs none /sys/kernel/debug 2>/dev/null
find /sys/kernel/debug -iname "*dpni*" 2>/dev/null | head
echo "=== phylink (dpaa2-mac shows interface) ==="
ip netns exec n1 cat /sys/class/net/eth2/phydev/uevent 2>/dev/null || echo "no phydev (fixed-link)"
echo "=== RX queue count active ==="
ip netns exec n1 cat /sys/class/net/eth2/queues/rx-0 2>/dev/null && ls /sys/class/net/eth2/queues/ | tr "\n" " "
echo "=== link partner via counters delta over 10G test ==="
ip netns exec n1 ethtool -S eth2 | grep -E "rx frames|tx frames|rx discarded|rx nobuffer|drop"
echo SCAN2_DONE
