#!/bin/sh
ls /sys/kernel/debug/ | head -30
echo "=== dpni.1 queues ==="
for f in /sys/kernel/debug/dpaa2-eth/dpni.1/*; do echo "--$f--"; head -12 "$f" 2>/dev/null; done
