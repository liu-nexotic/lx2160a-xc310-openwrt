#!/bin/sh
echo "=== debugfs fsl-mc tree ==="
find /sys/kernel/debug -iname "*dpmac*" -o -iname "*mac*" -maxdepth 3 2>/dev/null | grep -viE "mac80211|nfc" | head -8
echo "=== mc uapi major ==="
grep -i fsl /proc/devices
echo "=== phylink debug (netdev) ==="
cat /sys/class/net/eth2/phydev 2>/dev/null; ip netns exec n1 ls /sys/class/net/eth2/ | grep -iE "phy|speed|carrier"
ip netns exec n1 cat /sys/class/net/eth2/speed 2>/dev/null
